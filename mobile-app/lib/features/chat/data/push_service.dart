import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/router/app_router.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import 'chat_repository.dart';

/// FCM push for incoming chat messages. Registers this device's token with
/// the backend while signed in and opens the conversation when a
/// notification is tapped. A silent no-op unless the build sets
/// `PUSH_ENABLED=true` (see [AppConfig.pushEnabled]) and Firebase is set up.
class PushService {
  PushService(this._config, this._repo, this._openConversation, [this._openCommunityChat]);

  final AppConfig _config;
  final ChatRepository _repo;
  final void Function(String conversationId) _openConversation;
  final void Function(String communityId)? _openCommunityChat;

  String? _token;
  bool _started = false;
  final _subs = <StreamSubscription<Object?>>[];

  Future<void> start() async {
    if (!_config.pushEnabled || _started || kIsWeb) return;
    _started = true;
    try {
      await Firebase.initializeApp();
      final fcm = FirebaseMessaging.instance;
      final settings = await fcm.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      // register()/onRegistered hand out Firebase Installation IDs, which the
      // backend's FCM sender can't address; the token API is the right one here.
      // ignore: deprecated_member_use
      _token = await fcm.getToken();
      await _register();
      _subs
        // ignore: deprecated_member_use
        ..add(fcm.onTokenRefresh.listen((t) {
          _token = t;
          unawaited(_register());
        }))
        ..add(FirebaseMessaging.onMessageOpenedApp.listen(_onOpened));

      final initial = await fcm.getInitialMessage();
      if (initial != null) _onOpened(initial);
    } catch (e) {
      _started = false;
      if (kDebugMode) debugPrint('[push] not started: $e');
    }
  }

  Future<void> _register() async {
    final token = _token;
    if (token == null) return;
    try {
      await _repo.registerDevice(token, Platform.isIOS ? 'ios' : 'android');
    } catch (e) {
      if (kDebugMode) debugPrint('[push] register failed: $e');
    }
  }

  void _onOpened(RemoteMessage m) {
    if (m.data['type'] == 'COMMUNITY_CHAT') {
      final community = m.data['communityId'];
      if (community is String && community.isNotEmpty) _openCommunityChat?.call(community);
      return;
    }
    if (m.data['type'] != 'CHAT_MESSAGE') return;
    final id = m.data['conversationId'];
    if (id is String && id.isNotEmpty) _openConversation(id);
  }

  /// Call BEFORE the session ends: the unregister request needs the token.
  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    final token = _token;
    _token = null;
    if (!_started) return;
    _started = false;
    if (token == null) return;
    try {
      await _repo.unregisterDevice(token);
    } catch (_) {
      // Best effort; the backend also drops tokens FCM reports as dead.
    }
  }
}

/// Starts push after sign-in. Watch it once near the app root.
final pushServiceProvider = Provider<PushService>((ref) {
  final service = PushService(
    ref.watch(appConfigProvider),
    ref.watch(chatRepositoryProvider),
    // Admins read the same conversation under /admin/**; pushing the member
    // path would just bounce them back to the console dashboard.
    (id) => ref.read(routerProvider).push(
          (ref.read(currentUserProvider)?.isAdmin ?? false)
              ? AppRoutes.adminMessageThread(id)
              : AppRoutes.messageThread(id),
        ),
    (id) => ref.read(routerProvider).push(
          (ref.read(currentUserProvider)?.isAdmin ?? false)
              ? AppRoutes.adminCommunityChat(id)
              : AppRoutes.communityChat(id),
        ),
  );
  ref.listen(currentUserProvider, (prev, user) {
    if (user != null && prev == null) unawaited(service.start());
  }, fireImmediately: true);
  return service;
});
