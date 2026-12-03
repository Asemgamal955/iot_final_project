import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Registers each signed-in Android device for gas notifications.
class PushService {
  PushService._();
  static final instance = PushService._();
  static const _allowed = {
    'Rt7qfJmcigcu983BbGayPwzhHD43',
    'VNNMaIoHyVejWzGaBXghWXQO2Zy2',
  };
  final _messaging = FirebaseMessaging.instance;
  final _auth = FirebaseAuth.instance;
  StreamSubscription<String>? _refresh;
  String? _registeredToken;
  String? _registeredUid;

  String _key(String token) => base64Url.encode(utf8.encode(token)).replaceAll('=', '');

  void start() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _auth.authStateChanges().listen((user) async {
      await _refresh?.cancel();
      _refresh = null;
      if (user == null || !_allowed.contains(user.uid)) return;
      try {
        final settings = await _messaging.requestPermission();
        if (settings.authorizationStatus != AuthorizationStatus.authorized || _auth.currentUser?.uid != user.uid) return;
        final token = await _messaging.getToken();
        if (token != null && _auth.currentUser?.uid == user.uid) await _register(user.uid, token);
        _refresh = _messaging.onTokenRefresh.listen((token) {
          if (_auth.currentUser?.uid == user.uid) {
            _register(user.uid, token).catchError((Object e) => debugPrint('Push registration failed: $e'));
          }
        });
      } catch (e) {
        debugPrint('Push registration failed: $e');
      }
    });
  }

  Future<void> _register(String uid, String token) async {
    final ref = FirebaseDatabase.instance.ref('pushTokens/$uid');
    await ref.child(_key(token)).set(token);
    if (_auth.currentUser?.uid != uid) {
      // A logout raced with registration; do not leave this device enrolled.
      await ref.child(_key(token)).remove();
      return;
    }
    if (_registeredToken != null && _registeredUid == uid && _registeredToken != token) {
      await ref.child(_key(_registeredToken!)).remove();
    }
    _registeredUid = uid;
    _registeredToken = token;
  }

  Future<void> unregister() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await _refresh?.cancel();
    final uid = _auth.currentUser?.uid;
    final token = _registeredToken ?? await _messaging.getToken();
    if (uid != null && token != null && _allowed.contains(uid)) {
      await FirebaseDatabase.instance.ref('pushTokens/$uid/${_key(token)}').remove();
    }
    _registeredUid = null;
    _registeredToken = null;
  }
}
