import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../shared/providers/ads_provider.dart';
import '../../../shared/widgets/wasla_logo.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const String _scope = 'home';

  final _scrollController = ScrollController();

  AdsNotifier get _ads => ref.read(adsListProvider(_scope).notifier);

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _ads.load(refresh: true));
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _ads.load();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adsState = ref.watch(adsListProvider(_scope));
    final featured = ref.watch(featuredAdsProvider);
    final categories = ref.watch(categoriesProvider);
    final unread = ref.watch(unreadCountProvider);

    final screenWidth = MediaQuery.of(context).size.width;
    final cardWidth = (screenWidth - 32 - 12) / 2;
    final cardHeight = adCardHeightForWidth(cardWidth);

    return Scaffold(
      backgroundColor: AppColors.neutral50,
      body: RefreshIndicator(
        color: AppColors.primary600,
        onRefresh: () async {
          ref.invalidate(featuredAdsProvider);
          ref.invalidate(categoriesProvider);
          await _ads.load(refresh: true);
        },
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            // ── App Bar ─────────────────────────────────────────
            SliverAppBar(
              floating: true,
              backgroundColor: AppColors.white,
              elevation: 0,
              title: const WaslaLogoFull(size: 32),
              actions: [
                Stack(
                  children: [
                    IconButton(
                      onPressed: () => context.push(AppRoutes.notifications),
                      icon: const Icon(Icons.notifications_outlined, color: AppColors.neutral700),
                    ),
                    if (unread > 0)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: const BoxDecoration(
                            color: AppColors.error,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              unread > 9 ? '9+' : '$unread',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),

            // ── Search Bar ──────────────────────────────────────
            SliverToBoxAdapter(
              child: GestureDetector(
                onTap: () => context.go(AppRoutes.explore),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppColors.neutral100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.neutral200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search_rounded, color: AppColors.neutral400),
                        const SizedBox(width: 10),
                        Text(
                          'ابحث عن خدمة، إعلان...',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: AppColors.neutral400,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ── Categories ───────────────────────────────────────
            SliverToBoxAdapter(
              child: categories.when(
                data: (cats) => _CategoriesSection(categories: cats),
                loading: () => const SizedBox(height: 100),
                error: (_, __) => const SizedBox(),
              ),
            ),

            // ── Featured Ads ─────────────────────────────────────
            SliverToBoxAdapter(
              child: featured.when(
                data: (ads) => ads.isEmpty ? const SizedBox() : _FeaturedSection(ads: ads),
                loading: () => const SizedBox(height: 180),
                error: (_, __) => const SizedBox(),
              ),
            ),

            // ── Recent Ads Header ────────────────────────────────
            SliverToBoxAdapter(
              child: SectionHeader(
                title: 'أحدث الإعلانات',
                action: () => context.go(AppRoutes.explore),
              ),
            ),

            // ── Ads Grid ─────────────────────────────────────────
            if (adsState.error != null && adsState.ads.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: ErrorRetry(
                    message: AppStrings.errorAdList,
                    onRetry: () => _ads.load(refresh: true),
                  ),
                ),
              )
            else if (adsState.isLoading && adsState.ads.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (_, __) => const AdCardShimmer(),
                    childCount: 6,
                  ),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: cardHeight,
                  ),
                ),
              )
            else if (adsState.ads.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: 32),
                  child: EmptyState(
                    title: AppStrings.noAdsFound,
                    subtitle: AppStrings.noAdsDesc,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) {
                      if (i == adsState.ads.length) {
                        return adsState.hasMore
                            ? const Center(child: CircularProgressIndicator())
                            : const SizedBox();
                      }
                      return AdCard(ad: adsState.ads[i]);
                    },
                    childCount: adsState.ads.length + (adsState.hasMore ? 1 : 0),
                  ),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: cardHeight,
                  ),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }
}

// ── Categories Section ────────────────────────────────────────────
class _CategoriesSection extends StatelessWidget {
  const _CategoriesSection({required this.categories});
  final List<Map<String, dynamic>> categories;

  static const _catIcons = {
    'services': '🔧',
    'jobs': '💼',
    'real-estate': '🏠',
    'vehicles': '🚗',
    'goods': '📦',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'الأقسام'),
        SizedBox(
          height: 90,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (ctx, i) {
              final cat = categories[i];
              final slug = cat['slug'] as String? ?? '';
              final icon = _catIcons[slug] ?? cat['icon'] as String? ?? '📦';

              return GestureDetector(
                onTap: () => ctx.go('${AppRoutes.explore}?category=${cat['id']}'),
                child: Column(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.neutral200),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.neutral900.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Center(child: Text(icon, style: const TextStyle(fontSize: 26))),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      cat['name_ar'] as String? ?? '',
                      style: Theme.of(ctx).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ── Featured Ads Horizontal List ──────────────────────────────────
class _FeaturedSection extends StatelessWidget {
  const _FeaturedSection({required this.ads});
  final List<Map<String, dynamic>> ads;

  @override
  Widget build(BuildContext context) {
    const cardWidth = 200.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: '⭐ إعلانات مميزة',
          action: () => context.go('${AppRoutes.explore}?featured=true'),
        ),
        SizedBox(
          height: adCardHeightForWidth(cardWidth),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: ads.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (ctx, i) => SizedBox(
              width: cardWidth,
              child: AdCard(ad: ads[i]),
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
