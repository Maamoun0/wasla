import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/providers/ads_provider.dart';
import '../../../shared/widgets/wasla_logo.dart' show AdCard, AdCardShimmer, EmptyState, ErrorRetry, adCardHeightForWidth;

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  static const String _scope = 'explore';

  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _isGridView = true;
  String? _appliedParamsKey;

  AdsNotifier get _ads => ref.read(adsListProvider(_scope).notifier);

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRouteParams();
  }

  /// روابط الرئيسية بتيجي هنا ومعاها فلتر: /explore?category=3 أو ?featured=true.
  /// قبل كده الشاشة كانت بتتجاهل الباراميترز، فدوس على قسم كان بيوصلك لنفس
  /// القائمة من غير فلتر.
  void _syncRouteParams() {
    final params = GoRouterState.of(context).uri.queryParameters;
    final key = [params['category'], params['featured'], params['q']].join('|');
    if (key == _appliedParamsKey) return;
    _appliedParamsKey = key;

    if (params.isEmpty) return;

    final filter = AdsFilter(
      categoryId: params['category'],
      featuredOnly: params['featured'] == 'true',
      query: params['q'],
    );
    if (params['q'] != null) _searchCtrl.text = params['q']!;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ads.applyFilter(filter);
    });
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 200) {
      _ads.load();
    }
  }

  void _search(String q) {
    _ads.setQuery(q);
  }

  void _showFilters() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _FilterSheet(),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adsState = ref.watch(adsListProvider(_scope));

    final screenWidth = MediaQuery.of(context).size.width;
    final cardWidth = (screenWidth - 32 - 12) / 2;
    final cardHeight = adCardHeightForWidth(cardWidth);

    return Scaffold(
      backgroundColor: AppColors.neutral50,
      body: SafeArea(
        child: Column(
          children: [
            // ── Search Bar ───────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onSubmitted: _search,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'ابحث عن خدمة، إعلان...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _search('');
                                  setState(() {});
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                      ),
                      onChanged: (v) {
                        setState(() {});
                        if (v.isEmpty) _search('');
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _showFilters,
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: adsState.filter.hasActiveFilters
                                ? AppColors.primary600
                                : AppColors.neutral200,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.tune_rounded,
                          color: adsState.filter.hasActiveFilters
                              ? AppColors.primary600
                              : AppColors.neutral600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── View Toggle + Count ──────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Text(
                    adsState.isLoading
                        ? 'جاري البحث...'
                        : 'تم العثور على ${adsState.ads.length} نتيجة',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const Spacer(),
                  _ViewToggle(
                    isGrid: _isGridView,
                    onToggle: (v) => setState(() => _isGridView = v),
                  ),
                ],
              ),
            ),

            // ── Results ──────────────────────────────────────
            Expanded(
              child: adsState.error != null && adsState.ads.isEmpty
                  ? ErrorRetry(
                      message: AppStrings.errorAdList,
                      onRetry: () => _ads.load(refresh: true),
                    )
                  : adsState.isLoading && adsState.ads.isEmpty
                      ? _buildShimmer(cardHeight)
                      : adsState.ads.isEmpty
                          ? EmptyState(
                              title: AppStrings.noAdsFound,
                              subtitle: AppStrings.noAdsDesc,
                              action: TextButton(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _ads.clearFilters();
                                },
                                child: const Text('مسح الفلاتر'),
                              ),
                            )
                          : RefreshIndicator(
                              color: AppColors.primary600,
                              onRefresh: () => _ads.load(refresh: true),
                              child: _isGridView
                                  ? _buildGrid(adsState, cardHeight)
                                  : _buildList(adsState),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShimmer(double cardHeight) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: cardHeight,
      ),
      itemCount: 6,
      itemBuilder: (_, __) => const AdCardShimmer(),
    );
  }

  Widget _buildGrid(AdsState adsState, double cardHeight) {
    return GridView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: cardHeight,
      ),
      itemCount: adsState.ads.length + (adsState.hasMore ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == adsState.ads.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ),
          );
        }
        return AdCard(ad: adsState.ads[i]);
      },
    );
  }

  Widget _buildList(AdsState adsState) {
    return ListView.separated(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      itemCount: adsState.ads.length + (adsState.hasMore ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        if (i == adsState.ads.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ),
          );
        }
        return AdCard(ad: adsState.ads[i]);
      },
    );
  }
}

// ── View Toggle ───────────────────────────────────────────────────
class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.isGrid, required this.onToggle});
  final bool isGrid;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.neutral100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          _ToggleBtn(icon: Icons.grid_view_rounded, isActive: isGrid, onTap: () => onToggle(true)),
          _ToggleBtn(icon: Icons.view_list_rounded, isActive: !isGrid, onTap: () => onToggle(false)),
        ],
      ),
    );
  }
}

class _ToggleBtn extends StatelessWidget {
  const _ToggleBtn({required this.icon, required this.isActive, required this.onTap});
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primary600 : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(icon, size: 18, color: isActive ? Colors.white : AppColors.neutral500),
      ),
    );
  }
}

// ── Filter Bottom Sheet ───────────────────────────────────────────
class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet();

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  static const String _scope = 'explore';
  static const double _maxSlider = 50000;

  String? _adType;
  double _minPrice = 0;
  double _maxPrice = _maxSlider;

  @override
  void initState() {
    super.initState();
    // الفلتر الحالي هو نقطة البداية، فالشيت مش بيمسح باقي الفلاتر لما يتفتح.
    final current = ref.read(adsListProvider(_scope)).filter;
    _adType = current.adType;
    _minPrice = current.minPrice ?? 0;
    _maxPrice = current.maxPrice ?? _maxSlider;
  }

  void _apply() {
    final notifier = ref.read(adsListProvider(_scope).notifier);
    final current = ref.read(adsListProvider(_scope)).filter;

    notifier.applyFilter(
      current.copyWith(
        adType: _adType,
        minPrice: _minPrice > 0 ? _minPrice : null,
        maxPrice: _maxPrice < _maxSlider ? _maxPrice : null,
      ),
    );
    Navigator.pop(context);
  }

  void _clearAll() {
    ref.read(adsListProvider(_scope).notifier).clearFilters();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 0, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.neutral200,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          Text('الفلاتر', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 20),

          Text('نوع الإعلان', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: [
              _FilterChip(
                label: 'الكل',
                selected: _adType == null,
                onTap: () => setState(() => _adType = null),
              ),
              _FilterChip(
                label: 'معروض',
                selected: _adType == 'offering',
                onTap: () => setState(() => _adType = 'offering'),
              ),
              _FilterChip(
                label: 'مطلوب',
                selected: _adType == 'seeking',
                onTap: () => setState(() => _adType = 'seeking'),
              ),
            ],
          ),
          const SizedBox(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('نطاق السعر', style: Theme.of(context).textTheme.titleSmall),
              Text(
                '${_minPrice.toInt()} — ${_maxPrice.toInt()} ج.م',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          RangeSlider(
            values: RangeValues(_minPrice, _maxPrice),
            min: 0,
            max: _maxSlider,
            divisions: 100,
            activeColor: AppColors.primary600,
            onChanged: (v) => setState(() {
              _minPrice = v.start;
              _maxPrice = v.end;
            }),
          ),
          const SizedBox(height: 24),

          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _clearAll,
                  child: const Text('مسح الكل'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _apply,
                  child: const Text('تطبيق'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary600 : AppColors.neutral100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? AppColors.primary600 : AppColors.neutral200),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.neutral700,
          ),
        ),
      ),
    );
  }
}
