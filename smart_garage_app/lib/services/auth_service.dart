import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'push_service.dart';

abstract class AuthService {
  // Later: AuthService.instance = FirebaseAuthService();
  static AuthService instance = FirebaseAuthService();

  Stream<String?> get userChanges; // user email, or null when logged out
  bool get isAdmin;
  Future<void> login(String email, String password);
  Future<void> logout();
}

class FirebaseAuthService implements AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  @override
  Stream<String?> get userChanges => _auth.authStateChanges().map((user) => user?.email);

  @override
  bool get isAdmin => _auth.currentUser?.uid == 'VNNMaIoHyVejWzGaBXghWXQO2Zy2';

  @override
  Future<void> login(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<void> logout() async {
    await PushService.instance.unregister();
    await _auth.signOut();
  }
}

class FakeAuthService implements AuthService {
  final _controller = StreamController<String?>.broadcast();
  String? _user;

  // Fake rule: any email starting with "admin" is an admin.
  // With Firebase you will read a role from /users/{uid}/role instead.
  @override
  bool get isAdmin => _user != null && _user!.toLowerCase().startsWith('admin');

  @override
  Stream<String?> get userChanges async* {
    yield _user; // current state first, then every change
    yield* _controller.stream;
  }

  @override
  Future<void> login(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 500)); // fake network
    if (email.isEmpty || password.length < 6) {
      throw Exception('Invalid login');
    }
    _user = email;
    _controller.add(_user);
  }

  @override
  Future<void> logout() async {
    _user = null;
    _controller.add(null);
  }
}
