import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ── Supabase Client Provider ─────────────────────────────────────
final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

// ── Auth State (Stream) ──────────────────────────────────────────
final authStateProvider = StreamProvider<AuthState>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client.auth.onAuthStateChange;
});

/// الجلسة الحالية.
///
/// قبل كده كانت Provider عادية بتقرأ currentSession مرة واحدة، فمحدش كان
/// بياخد باله لما المستخدم يعمل logout أو التوكن ينتهي: الواجهة تفضل
/// شايفة المستخدم مسجّل دخول لحد ما يقفل التطبيق. دلوقتي بنسمع للـstream
/// فكل اللي بيعتمد عليها بيتحدّث لوحده.
final currentSessionProvider = Provider<Session?>((ref) {
  ref.watch(authStateProvider);
  return Supabase.instance.client.auth.currentSession;
});

final currentUserIdProvider = Provider<String?>((ref) {
  ref.watch(authStateProvider);
  return Supabase.instance.client.auth.currentUser?.id;
});

final isLoggedInProvider = Provider<bool>((ref) {
  return ref.watch(currentSessionProvider) != null;
});

/// الملف الشخصي الكامل لصاحب الحساب.
///
/// بييجي من RPC `ensure_my_profile` (SECURITY DEFINER) لأن جدول users مش
/// مقروء بالكامل من التطبيق بعد تقوية الصلاحيات، ورقم التليفون والإيميل
/// لازم يفضلوا لصاحب الحساب بس.
final currentUserProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;

  final client = ref.watch(supabaseClientProvider);
  final res = await client.rpc('ensure_my_profile');

  if (res is List && res.isNotEmpty) {
    return Map<String, dynamic>.from(res.first as Map);
  }
  if (res is Map) {
    return Map<String, dynamic>.from(res);
  }
  return null;
});

// ── Auth Notifier ─────────────────────────────────────────────────
class AuthNotifier extends StateNotifier<AsyncValue<void>> {
  final SupabaseClient _client;

  AuthNotifier(this._client) : super(const AsyncValue.data(null));

  Future<void> sendOtp(String phone) async {
    state = const AsyncValue.loading();
    try {
      await _client.auth.signInWithOtp(phone: phone);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> verifyOtp({
    required String phone,
    required String token,
  }) async {
    state = const AsyncValue.loading();
    try {
      await _client.auth.verifyOTP(
        phone: phone,
        token: token,
        type: OtpType.sms,
      );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> signInWithGoogle() async {
    state = const AsyncValue.loading();
    try {
      await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'wasla://login-callback',
      );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> signOut() async {
    state = const AsyncValue.loading();
    try {
      await _client.auth.signOut();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  /// تعديل الملف الشخصي.
  ///
  /// مفيش update مباشر على جدول users بعد تقوية الصلاحيات: الدالة دي
  /// بتعدّل الاسم والصورة والبايو والمدينة بس، ومش بتقدر تلمس
  /// user_type ولا is_id_verified ولا trust_score.
  Future<void> updateProfile({
    String? fullName,
    String? avatarUrl,
    String? bio,
    int? cityId,
  }) async {
    if (_client.auth.currentUser == null) return;

    await _client.rpc('update_my_profile', params: {
      'p_full_name': fullName,
      'p_avatar_url': avatarUrl,
      'p_bio': bio,
      'p_city_id': cityId,
    });
  }
}

final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<void>>(
  (ref) => AuthNotifier(ref.watch(supabaseClientProvider)),
);
