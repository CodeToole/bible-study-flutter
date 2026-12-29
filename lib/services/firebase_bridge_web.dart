import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Platform-neutral representation of a signed-in Google/Firebase user.
class CloudUser {
  final String uid;
  final String email;
  final String displayName;
  final String photoURL;
  final bool isTeacher;

  const CloudUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.photoURL,
    this.isTeacher = false,
  });

  factory CloudUser.fromJson(Map<String, dynamic> json) {
    return CloudUser(
      uid: (json['uid'] ?? '') as String,
      email: (json['email'] ?? '') as String,
      displayName: (json['displayName'] ?? '') as String,
      photoURL: (json['photoURL'] ?? '') as String,
      isTeacher: json['isTeacher'] == true,
    );
  }
}

class SignInOutcome {
  final bool ok;
  final CloudUser? user;
  final String? error;

  const SignInOutcome({required this.ok, this.user, this.error});
}

JSObject? _getBridge() {
  final prop = globalContext.getProperty('bibleFirebase'.toJS);
  if (prop == null || prop.isUndefinedOrNull) return null;
  return prop as JSObject;
}

Future<JSObject?> _waitForBridge() async {
  for (int i = 0; i < 40; i++) {
    final b = _getBridge();
    if (b != null) return b;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return _getBridge();
}

CloudUser? _parseUserJson(String raw) {
  if (raw.trim().isEmpty) return null;
  try {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final uid = (map['uid'] ?? '') as String;
    if (uid.isEmpty) return null;
    return CloudUser.fromJson(map);
  } catch (_) {
    return null;
  }
}

/// Web implementation that talks directly to Firebase JS SDK v10 in web/index.html.
class FirebaseBridge {
  static bool get isSupported => true;

  static String get unsupportedPlatformMessage => '';

  static Future<void> subscribeAuth(void Function(CloudUser?) onChange) async {
    final bridge = await _waitForBridge();
    if (bridge == null) {
      onChange(null);
      return;
    }
    final jsCallback = ((JSString raw) {
      onChange(_parseUserJson(raw.toDart));
    }).toJS;
    bridge.callMethod('subscribeAuth'.toJS, jsCallback);
  }

  static Future<SignInOutcome> signInWithGoogle() async {
    final bridge = await _waitForBridge();
    if (bridge == null) {
      return const SignInOutcome(
        ok: false,
        error: 'Firebase Auth is still loading. Please try again in a moment.',
      );
    }
    try {
      final promise = bridge.callMethod('signInWithGoogle'.toJS) as JSPromise<JSString>;
      final raw = (await promise.toDart).toDart;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['ok'] == true && decoded['user'] is Map<String, dynamic>) {
        return SignInOutcome(
          ok: true,
          user: CloudUser.fromJson(decoded['user'] as Map<String, dynamic>),
        );
      }
      return SignInOutcome(
        ok: false,
        error: (decoded['message'] ?? 'Google sign-in failed.').toString(),
      );
    } catch (e) {
      return SignInOutcome(ok: false, error: 'Google sign-in failed: $e');
    }
  }

  static Future<void> signOut() async {
    final bridge = await _waitForBridge();
    if (bridge == null) return;
    final promise = bridge.callMethod('signOut'.toJS) as JSPromise<JSString>;
    await promise.toDart;
  }

  static Future<Map<String, dynamic>> fetchAllCloudData(String uid) async {
    final bridge = await _waitForBridge();
    if (bridge == null) {
      return const {'bookmarks': [], 'highlights': [], 'commentaries': []};
    }
    final promise = bridge.callMethod('fetchAllCloudData'.toJS, uid.toJS) as JSPromise<JSString>;
    final raw = (await promise.toDart).toDart;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<String> saveBookmark(
    String uid,
    Map<String, dynamic> data,
  ) async {
    final bridge = await _waitForBridge();
    if (bridge == null) return '';
    final promise = bridge.callMethod(
      'saveBookmark'.toJS,
      uid.toJS,
      jsonEncode(data).toJS,
    ) as JSPromise<JSString>;
    return (await promise.toDart).toDart;
  }

  static Future<void> deleteBookmark(String uid, String docId) async {
    final bridge = await _waitForBridge();
    if (bridge == null) return;
    final promise = bridge.callMethod(
      'deleteBookmark'.toJS,
      uid.toJS,
      docId.toJS,
    ) as JSPromise<JSString>;
    await promise.toDart;
  }

  static Future<String> saveHighlight(
    String uid,
    Map<String, dynamic> data,
  ) async {
    final bridge = await _waitForBridge();
    if (bridge == null) return '';
    final promise = bridge.callMethod(
      'saveHighlight'.toJS,
      uid.toJS,
      jsonEncode(data).toJS,
    ) as JSPromise<JSString>;
    return (await promise.toDart).toDart;
  }

  static Future<void> deleteHighlight(String uid, String docId) async {
    final bridge = await _waitForBridge();
    if (bridge == null) return;
    final promise = bridge.callMethod(
      'deleteHighlight'.toJS,
      uid.toJS,
      docId.toJS,
    ) as JSPromise<JSString>;
    await promise.toDart;
  }

  static Future<String> saveCommentary(
    String uid,
    Map<String, dynamic> data,
  ) async {
    final bridge = await _waitForBridge();
    if (bridge == null) return '';
    final promise = bridge.callMethod(
      'saveCommentary'.toJS,
      uid.toJS,
      jsonEncode(data).toJS,
    ) as JSPromise<JSString>;
    return (await promise.toDart).toDart;
  }

  static Future<void> deleteCommentary(String uid, String docId) async {
    final bridge = await _waitForBridge();
    if (bridge == null) return;
    final promise = bridge.callMethod(
      'deleteCommentary'.toJS,
      uid.toJS,
      docId.toJS,
    ) as JSPromise<JSString>;
    await promise.toDart;
  }

  static Future<Map<String, dynamic>> mergeGuestData(
    String uid,
    Map<String, dynamic> payload,
  ) async {
    final bridge = await _waitForBridge();
    if (bridge == null) {
      return const {
        'addedBookmarks': 0,
        'addedHighlights': 0,
        'addedCommentaries': 0,
      };
    }
    final promise = bridge.callMethod(
      'mergeGuestData'.toJS,
      uid.toJS,
      jsonEncode(payload).toJS,
    ) as JSPromise<JSString>;
    final raw = (await promise.toDart).toDart;
    return jsonDecode(raw) as Map<String, dynamic>;
  }
}
