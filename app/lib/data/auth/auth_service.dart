import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class AuthService {
  AuthService(this._supabase);

  final SupabaseClient _supabase;
  static const _deviceIdKey = 'device_id';

  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  User? get currentUser => _supabase.auth.currentUser;

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<void> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    await _supabase.auth.signUp(
      email: email,
      password: password,
    );
  }

  Future<void> signInWithGoogle() async {
    // For production, this would use native Google Sign-In and then
    // signInWithIdToken. For this blueprint scope, we use OAuth.
    await _supabase.auth.signInWithOAuth(
      OAuthProvider.google,
      // For Windows dev, we might need a specific redirect URL or handling.
      // supabase_flutter handles most of this.
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  /// Unique identity for this device (persisted in SharedPreferences).
  /// Used for sync watermarks and avoiding echoing own changes.
  Future<String> getDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    var deviceId = prefs.getString(_deviceIdKey);
    if (deviceId == null) {
      deviceId = const Uuid().v4();
      await prefs.setString(_deviceIdKey, deviceId);
    }
    return deviceId;
  }
}
