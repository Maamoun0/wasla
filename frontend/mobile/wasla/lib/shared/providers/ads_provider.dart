import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/formatters.dart';
import '../../features/auth/providers/auth_provider.dart';

const Object _unset = Object();

// ── Ad Detail ─────────────────────────────────────────────────────
/// تفاصيل إعلان واحد.
///
/// ملاحظة أمنية: مفيش `users(phone)` هنا. رقم المعلن بييجي من RPC
/// `get_ad_contact` لحظة ما المستخدم يدوس اتصال أو واتساب، مش مع كل إعلان.
final adDetailProvider =
    FutureProvider.family<Map<String, dynamic>?, String>((ref, id) async {
  final client = ref.watch(supabaseClientProvider);
  final response = await client
      .from('ads')
      .select('''
        *,
        ad_media(*),
        ad_fields(*, category_fields(label_ar, label_en, field_type)),
        users(full_name, avatar_url, trust_score, is_id_verified, created_at),
        cities(name_ar),
        districts(name_ar),
        categories(name_ar, name_en)
      ''')
      .eq('id', id)
      .single();
  return response;
});

// ── Filter ────────────────────────────────────────────────────────
class AdsFilter {
  final String? categoryId;
  final int? cityId;
  final String? adType;
  final double? minPrice;
  final double? maxPrice;
  final bool featuredOnly;
  final String? query;
  final int page;
  final int limit;

  const AdsFilter({
    this.categoryId,
    this.cityId,
    this.adType,
    this.minPrice,
    this.maxPrice,
    this.featuredOnly = false,
    this.query,
    this.page = 1,
    this.limit = 20,
  });

  /// copyWith يقدر يرجّع أي حقل لـ null، لأن القيمة الافتراضية `_unset`
  /// وليست null. قبل كده مفيش طريقة تشيل فلتر واحد من غير ما تمسح الكل.
  AdsFilter copyWith({
    Object? categoryId = _unset,
    Object? cityId = _unset,
    Object? adType = _unset,
    Object? minPrice = _unset,
    Object? maxPrice = _unset,
    Object? featuredOnly = _unset,
    Object? query = _unset,
    Object? page = _unset,
    Object? limit = _unset,
  }) {
    return AdsFilter(
      categoryId: identical(categoryId, _unset) ? this.categoryId : categoryId as String?,
      cityId: identical(cityId, _unset) ? this.cityId : cityId as int?,
      adType: identical(adType, _unset) ? this.adType : adType as String?,
      minPrice: identical(minPrice, _unset) ? this.minPrice : minPrice as double?,
      maxPrice: identical(maxPrice, _unset) ? this.maxPrice : maxPrice as double?,
      featuredOnly:
          identical(featuredOnly, _unset) ? this.featuredOnly : featuredOnly as bool,
      query: identical(query, _unset) ? this.query : query as String?,
      page: identical(page, _unset) ? this.page : page as int,
      limit: identical(limit, _unset) ? this.limit : limit as int,
    );
  }

  bool get hasActiveFilters =>
      categoryId != null ||
      cityId != null ||
      adType != null ||
      minPrice != null ||
      maxPrice != null ||
      featuredOnly ||
      (query != null && query!.isNotEmpty);
}

// ── State ─────────────────────────────────────────────────────────
class AdsState {
  final List<Map<String, dynamic>> ads;
  final bool isLoading;
  final bool hasMore;
  final String? error;
  final AdsFilter filter;

  const AdsState({
    this.ads = const [],
    this.isLoading = false,
    this.hasMore = true,
    this.error,
    this.filter = const AdsFilter(),
  });

  AdsState copyWith({
    List<Map<String, dynamic>>? ads,
    bool? isLoading,
    bool? hasMore,
    Object? error = _unset,
    AdsFilter? filter,
  }) {
    return AdsState(
      ads: ads ?? this.ads,
      isLoading: isLoading ?? this.isLoading,
      hasMore: hasMore ?? this.hasMore,
      error: identical(error, _unset) ? this.error : error as String?,
      filter: filter ?? this.filter,
    );
  }
}

// ── Notifier ──────────────────────────────────────────────────────
class AdsNotifier extends StateNotifier<AdsState> {
  AdsNotifier(this._client) : super(const AdsState());

  final SupabaseClient _client;
  int _requestId = 0;

  static const String _adSelect = '''
    id, title, price, price_type, city_id, category_id, is_featured, is_urgent,
    views_count, published_at, status, ad_type, created_at,
    ad_media(url, is_primary, sort_order),
    cities(name_ar),
    categories(name_ar)
  ''';

  Future<void> load({AdsFilter? filter, bool refresh = false}) async {
    final f = filter ?? state.filter;

    // تحميل صفحة إضافية أثناء تحميل جاري: نتجاهله. لكن تغيير فلتر
    // أثناء التحميل لازم يعدّي، وإلا النتيجة تفضل لفلتر قديم.
    if (state.isLoading && !refresh) return;
    if (!state.hasMore && !refresh) return;

    final requestId = ++_requestId;

    state = state.copyWith(
      isLoading: true,
      error: null,
      filter: f,
      ads: refresh ? const [] : state.ads,
      hasMore: refresh ? true : state.hasMore,
    );

    try {
      var query = _client
          .from('ads')
          .select(_adSelect)
          .eq('status', 'active')
          .isFilter('deleted_at', null);

      if (f.categoryId != null) query = query.eq('category_id', f.categoryId!);
      if (f.cityId != null) query = query.eq('city_id', f.cityId!);
      if (f.adType != null) query = query.eq('ad_type', f.adType!);
      if (f.featuredOnly) query = query.eq('is_featured', true);
      if (f.minPrice != null) query = query.gte('price', f.minPrice!);
      if (f.maxPrice != null) query = query.lte('price', f.maxPrice!);

      // البحث النصي: كان بيتبعت في الفلتر ومحدش بيستخدمه، فالبحث مكانش بيعمل حاجة.
      final search = sanitizeSearchQuery(f.query ?? '');
      if (search.isNotEmpty) {
        query = query.or('title.ilike.%$search%,description.ilike.%$search%');
      }

      final offset = refresh ? 0 : state.ads.length;
      final results = await query
          .order('is_featured', ascending: false)
          .order('created_at', ascending: false)
          .order('id', ascending: true)
          .range(offset, offset + f.limit - 1);

      if (requestId != _requestId) return; // طلب أحدث سبق ده

      final newAds = results.cast<Map<String, dynamic>>();
      state = state.copyWith(
        ads: refresh ? newAds : [...state.ads, ...newAds],
        hasMore: newAds.length == f.limit,
        isLoading: false,
        filter: f,
      );
    } catch (e) {
      if (requestId != _requestId) return;
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
        filter: f,
      );
    }
  }

  Future<void> refresh() => load(refresh: true);

  Future<void> applyFilter(AdsFilter filter) => load(filter: filter, refresh: true);

  Future<void> setQuery(String? query) {
    final q = (query == null || query.trim().isEmpty) ? null : query.trim();
    return load(filter: state.filter.copyWith(query: q), refresh: true);
  }

  Future<void> setCategory(String? categoryId) {
    return load(filter: state.filter.copyWith(categoryId: categoryId), refresh: true);
  }

  Future<void> setFeaturedOnly(bool value) {
    return load(filter: state.filter.copyWith(featuredOnly: value), refresh: true);
  }

  Future<void> clearFilters() => load(filter: const AdsFilter(), refresh: true);
}

/// كل شاشة ليها قائمتها وفلترها.
///
/// قبل كده كان فيه provider واحد للكل، ففلتر البحث في "اكتشف" كان بيسرّب
/// لـ"الرئيسية" والعكس.
final adsListProvider =
    StateNotifierProvider.family<AdsNotifier, AdsState, String>((ref, scope) {
  return AdsNotifier(ref.watch(supabaseClientProvider));
});

// ── Featured Ads ──────────────────────────────────────────────────
final featuredAdsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final res = await client
      .from('ads')
      .select('''
        id, title, price, price_type, city_id, category_id, is_featured, is_urgent,
        ad_media(url, is_primary), cities(name_ar), categories(name_ar)
      ''')
      .eq('status', 'active')
      .isFilter('deleted_at', null)
      .eq('is_featured', true)
      .order('published_at', ascending: false)
      .limit(10);
  return (res as List).cast<Map<String, dynamic>>();
});

// ── Catalog ───────────────────────────────────────────────────────
final categoriesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final res = await client
      .from('categories')
      .select()
      .eq('is_active', true)
      .eq('level', 1)
      .order('sort_order');
  return (res as List).cast<Map<String, dynamic>>();
});

final subCategoriesProvider =
    FutureProvider.family<List<Map<String, dynamic>>, int>((ref, parentId) async {
  final client = ref.watch(supabaseClientProvider);
  final res = await client
      .from('categories')
      .select()
      .eq('parent_id', parentId)
      .eq('is_active', true)
      .order('sort_order');
  return (res as List).cast<Map<String, dynamic>>();
});

/// الحقول الديناميكية لقسم معيّن (مساحة، موديل، حالة...).
final categoryFieldsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, int>((ref, categoryId) async {
  final client = ref.watch(supabaseClientProvider);
  final res = await client
      .from('category_fields')
      .select()
      .eq('category_id', categoryId)
      .order('sort_order');
  return (res as List).cast<Map<String, dynamic>>();
});

final citiesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final res = await client
      .from('cities')
      .select('id, name_ar, governorate_id')
      .eq('is_active', true)
      .order('name_ar');
  return (res as List).cast<Map<String, dynamic>>();
});

final districtsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, int>((ref, cityId) async {
  final client = ref.watch(supabaseClientProvider);
  final res = await client
      .from('districts')
      .select('id, name_ar')
      .eq('city_id', cityId)
      .order('name_ar');
  return (res as List).cast<Map<String, dynamic>>();
});

// ── Favorites ─────────────────────────────────────────────────────
final favoritesProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return Stream.value(const []);

  return client
      .from('favorites')
      .stream(primaryKey: ['id'])
      .eq('user_id', userId)
      .map((data) => data.cast<Map<String, dynamic>>());
});

Future<void> toggleFavorite({
  required SupabaseClient client,
  required String adId,
  required String userId,
  required bool isFavorited,
}) async {
  if (isFavorited) {
    await client.from('favorites').delete().eq('user_id', userId).eq('ad_id', adId);
  } else {
    await client.from('favorites').insert({'user_id': userId, 'ad_id': adId});
  }
}

// ── My Ads ────────────────────────────────────────────────────────
final myAdsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, status) async {
  final client = ref.watch(supabaseClientProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];

  final res = await client
      .from('ads')
      .select('''
        id, title, price, price_type, views_count, contacts_count, favorites_count,
        created_at, expires_at, rejection_reason, is_featured, status,
        ad_media(url, is_primary),
        cities(name_ar)
      ''')
      .eq('user_id', userId)
      .eq('status', status)
      .order('created_at', ascending: false);
  return (res as List).cast<Map<String, dynamic>>();
});

// ── Notifications ─────────────────────────────────────────────────
final notificationsProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return Stream.value(const []);

  return client
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', userId)
      .order('created_at', ascending: false)
      .map((data) => data.cast<Map<String, dynamic>>());
});

final unreadCountProvider = Provider<int>((ref) {
  final notifs = ref.watch(notificationsProvider);
  return notifs.maybeWhen(
    data: (list) => list.where((n) => n['is_read'] == false).length,
    orElse: () => 0,
  );
});
