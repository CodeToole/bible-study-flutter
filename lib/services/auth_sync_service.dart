import 'package:flutter/foundation.dart';
import 'firebase_bridge.dart';
import 'storage_service.dart';

/// Manages optional Google Sign-In and Cloud Firestore sync.
/// Guest mode is always the default and works 100% offline.
class AuthSyncService {
  AuthSyncService._();
  static final AuthSyncService instance = AuthSyncService._();

  final ValueNotifier<CloudUser?> userNotifier = ValueNotifier<CloudUser?>(null);
  final ValueNotifier<bool> busyNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String?> errorNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<String?> statusNotifier = ValueNotifier<String?>(null);

  bool _initialized = false;
  String? _lastSyncedUid;

  CloudUser? get currentUser => userNotifier.value;
  bool get isSignedIn => currentUser != null;
  bool get isSupported => FirebaseBridge.isSupported;
  String get unsupportedMessage => FirebaseBridge.unsupportedPlatformMessage;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await FirebaseBridge.subscribeAuth(_handleAuthChanged);
  }

  Future<void> _handleAuthChanged(CloudUser? user) async {
    userNotifier.value = user;
    if (user == null) {
      if (_lastSyncedUid != null) {
        _lastSyncedUid = null;
        StorageService.instance.restoreGuestMode();
      }
      statusNotifier.value = null;
      return;
    }

    if (_lastSyncedUid == user.uid) return;
    _lastSyncedUid = user.uid;
    await _mergeAndPullCloudData(user.uid);
  }

  Future<void> _mergeAndPullCloudData(String uid) async {
    busyNotifier.value = true;
    errorNotifier.value = null;
    try {
      final storage = StorageService.instance;
      final guestPayload = storage.buildGuestMergePayload();
      final hasGuestItems =
          (guestPayload['bookmarks'] as List).isNotEmpty ||
          (guestPayload['highlights'] as List).isNotEmpty ||
          (guestPayload['commentaries'] as List).isNotEmpty;

      String? mergeNote;
      if (hasGuestItems) {
        final merged = await FirebaseBridge.mergeGuestData(uid, guestPayload);
        final bmCount = (merged['addedBookmarks'] as num?)?.toInt() ?? 0;
        final hlCount = (merged['addedHighlights'] as num?)?.toInt() ?? 0;
        final cmCount = (merged['addedCommentaries'] as num?)?.toInt() ?? 0;
        // Clear local guest copies ONLY after the cloud merge succeeds.
        await storage.clearGuestDataAfterCloudMerge();
        final total = bmCount + hlCount + cmCount;
        if (total > 0) {
          final suffix = total == 1 ? '' : 's';
          mergeNote = 'Merged $total local item$suffix into your account.';
        }
      }

      final snapshot = await FirebaseBridge.fetchAllCloudData(uid);
      storage.applyCloudSnapshot(uid, snapshot);
      statusNotifier.value = mergeNote ?? 'Synced with your Google account.';
    } catch (e) {
      errorNotifier.value = 'Cloud sync error: $e';
    } finally {
      busyNotifier.value = false;
    }
  }

  Future<bool> signInWithGoogle() async {
    errorNotifier.value = null;
    statusNotifier.value = null;
    if (!isSupported) {
      errorNotifier.value = unsupportedMessage;
      return false;
    }
    busyNotifier.value = true;
    try {
      final outcome = await FirebaseBridge.signInWithGoogle();
      if (!outcome.ok) {
        errorNotifier.value = outcome.error ?? 'Google sign-in failed.';
        return false;
      }
      if (outcome.user != null) {
        userNotifier.value = outcome.user;
        if (_lastSyncedUid != outcome.user!.uid) {
          _lastSyncedUid = outcome.user!.uid;
          await _mergeAndPullCloudData(outcome.user!.uid);
        }
      }
      return true;
    } catch (e) {
      errorNotifier.value = 'Google sign-in failed: $e';
      return false;
    } finally {
      busyNotifier.value = false;
    }
  }

  Future<void> refreshFromCloud() async {
    final user = currentUser;
    if (user == null || !isSupported) return;
    busyNotifier.value = true;
    errorNotifier.value = null;
    try {
      final snapshot = await FirebaseBridge.fetchAllCloudData(user.uid);
      StorageService.instance.applyCloudSnapshot(user.uid, snapshot);
      statusNotifier.value = 'Synced with your Google account.';
    } catch (e) {
      errorNotifier.value = 'Sync failed: $e';
    } finally {
      busyNotifier.value = false;
    }
  }

  Future<void> signOut() async {
    errorNotifier.value = null;
    statusNotifier.value = null;
    busyNotifier.value = true;
    try {
      await FirebaseBridge.signOut();
      _lastSyncedUid = null;
      userNotifier.value = null;
      StorageService.instance.restoreGuestMode();
    } catch (e) {
      errorNotifier.value = 'Sign-out failed: $e';
    } finally {
      busyNotifier.value = false;
    }
  }
}
