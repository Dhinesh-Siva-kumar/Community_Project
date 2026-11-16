import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../chat/data/push_service.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_entities.dart';
import '../../domain/repositories/auth_repository.dart';

/// App-wide session state. The router redirects purely off this.
sealed class AuthState {
  const AuthState();
}

/// Splash is still checking the stored token.
final class AuthUnknown extends AuthState {
  const AuthUnknown();
}

final class Authenticated extends AuthState {
  const Authenticated(this.user);
  final AppUser user;
}

final class Unauthenticated extends AuthState {
  const Unauthenticated({this.sessionExpired = false});

  /// True when we got here because the refresh token was rejected, so the
  /// Greeting screen can explain why the user was signed out.
  final bool sessionExpired;
}

class AuthController extends Notifier<AuthState> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() => const AuthUnknown();

  /// Splash: stored token → `GET /auth/me`. Throws `ApiException` when the
  /// server can't be reached so the splash screen can offer a retry.
  Future<void> restoreSession() async {
    final user = await _repo.restoreSession();
    state = user != null ? Authenticated(user) : const Unauthenticated();
  }

  Future<void> login({required String identifier, required String password}) async {
    final user = await _repo.login(identifier: identifier, password: password);
    state = Authenticated(user);
  }

  Future<void> register(RegistrationData data) async {
    final user = await _repo.register(data);
    state = Authenticated(user);
  }

  /// Signs in when the backend can; otherwise returns [GoogleNeedsUsername].
  Future<GoogleAuthOutcome> googleInitiate({required String credential, int? countryId}) async {
    final outcome = await _repo.googleInitiate(credential: credential, countryId: countryId);
    if (outcome is GoogleSignedIn) state = Authenticated(outcome.user);
    return outcome;
  }

  Future<void> completeGoogleSignUp({
    required String credential,
    required String username,
    int? countryId,
  }) async {
    final user = await _repo.completeGoogleSignUp(
      credential: credential,
      username: username,
      countryId: countryId,
    );
    state = Authenticated(user);
  }

  Future<void> logout() async {
    // Needs the session token, so it must run before the repository clears it.
    await ref.read(pushServiceProvider).stop();
    await _repo.logout();
    state = const Unauthenticated();
  }

  /// Reflects profile edits (name, photo) everywhere the session user shows.
  void updateUser(AppUser user) {
    if (state is Authenticated) state = Authenticated(user);
  }

  /// Called by `AuthInterceptor` when the refresh token is rejected.
  void onSessionExpired() {
    if (state is Authenticated) {
      state = const Unauthenticated(sessionExpired: true);
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// The signed-in user, or null while signed out / still restoring.
final currentUserProvider = Provider<AppUser?>((ref) {
  final auth = ref.watch(authControllerProvider);
  return auth is Authenticated ? auth.user : null;
});

/// Country list for the register form (public endpoint, cached for the
/// lifetime of the app).
final countriesProvider = FutureProvider<List<Country>>((ref) {
  return ref.watch(authRepositoryProvider).getCountries();
});
