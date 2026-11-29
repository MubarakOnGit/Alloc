import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'database_provider.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return supabase.auth.onAuthStateChange;
});

final currentUserProvider = Provider<User?>((ref) {
  final authStateAsync = ref.watch(authStateProvider);
  return authStateAsync.value?.session?.user ??
      ref.watch(supabaseClientProvider).auth.currentUser;
});

/// Formats raw Supabase / network errors into clean, friendly user messages.
String formatAuthError(Object e) {
  if (e is AuthException) {
    final code = e.code?.toLowerCase() ?? '';
    final msg = e.message.toLowerCase();

    if (code == 'invalid_credentials' || msg.contains('invalid login credentials')) {
      return 'Incorrect email or password. Please check your spelling and try again.';
    }
    if (code == 'user_not_found' || msg.contains('user not found')) {
      return 'No account found with this email. Please register or check spelling.';
    }
    if (code == 'user_already_exists' || msg.contains('user already registered') || msg.contains('already exists')) {
      return 'An account already exists with this email. Please switch to Sign In.';
    }
    if (code == 'email_not_confirmed' || msg.contains('email not confirmed')) {
      return 'Please verify your email before signing in.';
    }
    if (code == 'over_email_send_rate_limit' || msg.contains('rate limit')) {
      return 'Too many email requests. Please wait a minute before trying again.';
    }
    if (code == 'unexpected_failure' || msg.contains('sending recovery email') || msg.contains('error sending')) {
      return 'Could not send email. Please check your Supabase SMTP sender address (must match a verified Resend domain).';
    }
    if (code == 'weak_password' || msg.contains('password')) {
      return e.message;
    }
    return e.message;
  }

  final raw = e.toString();
  // Strip out technical Dart/Supabase prefixes and status codes
  var cleaned = raw
      .replaceFirst(RegExp(r'^(AuthApiException|AuthException|Exception):\s*'), '')
      .split(RegExp(r',\s*statusCode:'))[0]
      .replaceFirst(RegExp(r'\(message:\s*'), '')
      .trim();

  if (cleaned.endsWith(')')) {
    cleaned = cleaned.substring(0, cleaned.length - 1);
  }

  if (cleaned.toLowerCase().contains('invalid login credentials')) {
    return 'Incorrect email or password. Please check your spelling and try again.';
  }

  return cleaned.isNotEmpty ? cleaned : 'Unable to complete request. Please try again.';
}

class AuthController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() {
    return const AsyncValue.data(null);
  }

  Future<void> signIn({required String email, required String password}) async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      await supabase.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<AuthResponse> signUp({required String email, required String password}) async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      final res = await supabase.auth.signUp(
        email: email.trim(),
        password: password,
      );
      state = const AsyncValue.data(null);
      return res;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> verifyOtp({
    required String email,
    required String token,
    OtpType type = OtpType.signup,
  }) async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      await supabase.auth.verifyOTP(
        email: email.trim(),
        token: token.trim(),
        type: type,
      );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> resendOtp({
    required String email,
    OtpType type = OtpType.signup,
  }) async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      await supabase.auth.resend(
        email: email.trim(),
        type: type,
      );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> sendPasswordResetEmail({required String email}) async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      await supabase.auth.resetPasswordForEmail(email.trim());
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> resetPasswordWithOtp({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      await supabase.auth.verifyOTP(
        email: email.trim(),
        token: token.trim(),
        type: OtpType.recovery,
      );
      await supabase.auth.updateUser(UserAttributes(password: newPassword));
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> signOut() async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      await supabase.auth.signOut();

      // Clear local database on sign out to prevent cross-account data leakage
      final db = ref.read(databaseProvider);
      await db.wipeAllData();

      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AsyncValue<void>>(() {
  return AuthController();
});
