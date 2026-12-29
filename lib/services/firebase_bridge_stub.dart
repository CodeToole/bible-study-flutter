import 'package:flutter/foundation.dart';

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

/// Non-web stub implementation. Keeps Windows ARM64 and desktop builds
/// completely free of native Firebase C++ SDK plugins.
class FirebaseBridge {
  static bool get isSupported => false;

  static String get unsupportedPlatformMessage {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'Android Google Sign-In requires google-services.json and an Android SHA-1 fingerprint in Firebase Console. Use the web version for Google sign-in right now, or continue in Guest Mode.';
    }
    return 'Google Sign-In is available in the web version. This desktop build runs in Guest Mode with local storage and JSON backup/restore.';
  }

  static Future<void> subscribeAuth(void Function(CloudUser?) onChange) async {
    onChange(null);
  }

  static Future<SignInOutcome> signInWithGoogle() async {
    return SignInOutcome(ok: false, error: unsupportedPlatformMessage);
  }

  static Future<void> signOut() async {}

  static Future<Map<String, dynamic>> fetchAllCloudData(String uid) async {
    return const {'bookmarks': [], 'highlights': [], 'commentaries': []};
  }

  static Future<String> saveBookmark(
    String uid,
    Map<String, dynamic> data,
  ) async =>
      '';

  static Future<void> deleteBookmark(String uid, String docId) async {}

  static Future<String> saveHighlight(
    String uid,
    Map<String, dynamic> data,
  ) async =>
      '';

  static Future<void> deleteHighlight(String uid, String docId) async {}

  static Future<String> saveCommentary(
    String uid,
    Map<String, dynamic> data,
  ) async =>
      '';

  static Future<void> deleteCommentary(String uid, String docId) async {}

  static Future<Map<String, dynamic>> mergeGuestData(
    String uid,
    Map<String, dynamic> payload,
  ) async {
    return const {
      'addedBookmarks': 0,
      'addedHighlights': 0,
      'addedCommentaries': 0,
    };
  }
}
