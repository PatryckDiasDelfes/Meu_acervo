import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:meu_acervo/core/config/app_config.dart';

class SessionController extends ChangeNotifier {
  SessionController(this._auth) {
    _subscription = _auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) recovering = true;
      if (state.event == AuthChangeEvent.signedOut) recovering = false;
      notifyListeners();
    }, onError: (Object _) {});
  }

  final GoTrueClient _auth;
  late final StreamSubscription<AuthState> _subscription;

  bool recovering = false;

  Future<void> sendPasswordReset(String email) {
    const redirect = AppConfig.authRecoveryRedirect;
    return _auth.resetPasswordForEmail(
      email,
      redirectTo: redirect.isEmpty
          ? (kIsWeb ? Uri.base.origin : 'app.meuacervo://auth/recovery')
          : redirect,
    );
  }

  Future<void> finishPasswordReset(String password) async {
    await _auth.updateUser(UserAttributes(password: password));
    recovering = false;
    notifyListeners();
  }

  Session? get session => _auth.currentSession;
  bool get isPremiumAdmin =>
      session?.user.appMetadata['meu_acervo_premium_admin'] == true;
  String? get account => session?.user.email;

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithPassword(email: email, password: password);
  }

  Future<bool> signUp(String email, String password) async {
    final response = await _auth.signUp(email: email, password: password);
    return response.session != null;
  }

  Future<void> signOut() => _auth.signOut();

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
