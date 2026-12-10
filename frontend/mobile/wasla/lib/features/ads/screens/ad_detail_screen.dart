import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/providers/ads_provider.dart';
import '../../../shared/widgets/wasla_logo.dart' show VerifiedBadge, EmptyState, ErrorRetry;
import '../../../features/auth/providers/auth_provider.dart';

class AdDetailScreen extends ConsumerStatefulWidget {
  const AdDetailScreen({super.key, required this.adId});
  final String adId;

  @override
  ConsumerState<AdDetailScreen> createState() => _AdDetailScreenState();
}

class _AdDetailScreenState extends ConsumerState<AdDetailScreen> {
  final _pageController = PageController();
  int _currentPhoto = 0;
  bool _descExpanded = false;
  bool _isContacting = false;

  @override
  void initState() {
    super.initState();
    _recordView();
  }

  /// تسجيل مشاهدة. قبل كده كان views_count بيتقرأ في إعلاناتي وعمره ما زاد،
  /// فكل إعلان كان بيقول 0 مشاهدة.
  Future<void> _recordView() async {
    final client = ref.read(supabaseClientProvider);
    final uid = ref.read(currentUserIdProvider);
    try {
      await client.from('ad_views').insert({
        'ad_id': widget.adId,
        if (uid != null) 'viewer_id': uid,
      });
    } catch (_) {
      // المشاهدة مش حرجة: لو فشلت مفيش داعي نزعج المستخدم.
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// رقم المعلن بييجي من RPC وقت الحاجة بس، ومش جزء من بيانات الإعلان.
  Future<void> _contact(String type) async {
    if (_isContacting) return;
    setState(() => _isContacting = true);

    String? phone;
    try {
      final res = await ref.read(supabaseClientProvider).rpc(
        'get_ad_contact',
        params: {'p_ad_id': widget.adId, 'p_channel': type},
      );
      phone = res is String ? res : null;
    } catch (_) {
      if (mounted) {
        setState(() => _isContacting = false);
        _snack(AppStrings.errorGeneral);
      }
      return;
    }

    if (!mounted) return;
    setState(() => _isContacting = false);

    if (phone == null || phone.trim().isEmpty) {
      _snack(AppStrings.callUnavailable);
      return;
    }

    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = type == 'whatsapp'
        ? Uri.parse('https://wa.me/$digits')
        : Uri.parse('tel:$digits');

    try {
      // منعملش canLaunchUrl الأول: على أندرويد 11+ بترجع false لو الـqueries
      // مش متظبطة، فكان الزرار يسكت من غير أي رسالة.
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) _snack(AppStrings.errorGeneral);
    } catch (_) {
      _snack(AppStrings.errorGeneral);
    }
  }

  void _showShareSheet(Map<String, dynamic> ad) {
    final title = ad['title'] as String? ?? '';
    final price = formatPrice(ad['price'], currency: AppStrings.egp);
    final city = (ad['cities'] as Map?)?['name_ar'] as String? ?? '';
    final text = [title, if (price.isNotEmpty) price, if (city.isNotEmpty) city].join('\n');

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        padding: EdgeInsets.fromLTRB(24, 0, 24, MediaQuery.of(context).padding.bottom + 24),
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 6,
                margin: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.neutral200,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            Text('مشاركة الإعلان', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
              title: const Text('واتساب', style: TextStyle(fontFamily: 'Cairo')),
              onTap: () async {
                Navigator.pop(sheetCtx);
                final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
                try {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                } catch (_) {
                  _snack(AppStrings.errorGeneral);
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.copy_rounded, color: AppColors.neutral600),
              title: const Text('نسخ التفاصيل', style: TextStyle(fontFamily: 'Cairo')),
              onTap: () async {
                Navigator.pop(sheetCtx);
                await Clipboard.setData(ClipboardData(text: text));
                _snack('تم نسخ تفاصيل الإعلان');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _report() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReportSheet(adId: widget.adId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adAsync = ref.watch(adDetailProvider(widget.adId));

    return adAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorRetry(
          message: AppStrings.errorAdLoad,
          onRetry: () => ref.invalidate(adDetailProvider(widget.adId)),
        ),
      ),
      data: (ad) {
        if (ad == null) {
          return const Scaffold(body: EmptyState(title: 'الإعلان غير موجود'));
        }

        final media = (ad['ad_media'] as List?)?.cast<Map<String, dynamic>>() ?? [];
        final user = ((ad['users'] as Map?) ?? const {}).cast<String, dynamic>();
        final cityName = (ad['cities'] as Map?)?['name_ar'] as String? ?? '';
        final distName = (ad['districts'] as Map?)?['name_ar'] as String? ?? '';
        final fields = (ad['ad_fields'] as List?)?.cast<Map<String, dynamic>>() ?? [];
        final isFeatured = ad['is_featured'] == true;
        final isUrgent = ad['is_urgent'] == true;
        final createdAt = ad['created_at'] != null
            ? DateTime.tryParse(ad['created_at'] as String)
            : null;

        // الصورة الرئيسية الأول.
        final sortedMedia = [...media]..sort(
            (a, b) => (b['is_primary'] == true ? 1 : 0) - (a['is_primary'] == true ? 1 : 0),
          );

        return Scaffold(
          backgroundColor: AppColors.neutral50,
          body: CustomScrollView(
            slivers: [
              // ── Photo Sliver ────────────────────────────────
              SliverAppBar(
                expandedHeight: 300,
                pinned: true,
                backgroundColor: AppColors.neutral900,
                leading: _CircleNavBtn(icon: Icons.arrow_back_ios_rounded, onTap: () => context.pop()),
                actions: [
                  _CircleNavBtn(icon: Icons.share_rounded, onTap: () => _showShareSheet(ad)),
                  _CircleNavBtn(icon: Icons.more_vert_rounded, onTap: _report),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    children: [
                      sortedMedia.isEmpty
                          ? Container(
                              color: AppColors.neutral200,
                              child: const Center(
                                child: Icon(Icons.image_outlined, size: 80, color: AppColors.neutral300),
                              ),
                            )
                          : PageView.builder(
                              controller: _pageController,
                              itemCount: sortedMedia.length,
                              onPageChanged: (i) => setState(() => _currentPhoto = i),
                              itemBuilder: (_, i) => CachedNetworkImage(
                                imageUrl: sortedMedia[i]['url'] as String,
                                fit: BoxFit.cover,
                                placeholder: (_, __) => Container(color: AppColors.neutral200),
                                errorWidget: (_, __, ___) => Container(
                                  color: AppColors.neutral200,
                                  child: const Center(
                                    child: Icon(Icons.broken_image_outlined, size: 48),
                                  ),
                                ),
                              ),
                            ),
                      if (sortedMedia.length > 1)
                        Positioned(
                          bottom: 12,
                          left: 0,
                          right: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              sortedMedia.length,
                              (i) => AnimatedContainer(
                                duration: AppDurations.fast,
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                width: i == _currentPhoto ? 20 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: i == _currentPhoto
                                      ? AppColors.white
                                      : AppColors.white.withOpacity(0.5),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (isFeatured)
                        const Positioned(
                          top: 12,
                          right: 16,
                          child: _Badge(label: '⭐ مميز', bg: AppColors.accent500),
                        ),
                      if (isUrgent)
                        Positioned(
                          top: 12,
                          right: isFeatured ? 90 : 16,
                          child: const _Badge(label: '🔴 عاجل', bg: AppColors.error),
                        ),
                    ],
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ad['title'] as String? ?? '',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 10),
                      _PriceRow(ad: ad),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          const Icon(Icons.location_on_rounded, size: 16, color: AppColors.neutral400),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              [cityName, if (distName.isNotEmpty) distName]
                                  .where((s) => s.isNotEmpty)
                                  .join(' — '),
                              style: Theme.of(context).textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Icon(Icons.access_time_rounded, size: 14, color: AppColors.neutral400),
                          const SizedBox(width: 4),
                          Text(
                            createdAt != null ? formatRelative(createdAt) : '',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(),

                      // ── Dynamic Fields ─────────────────────
                      if (fields.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _DynamicFieldsGrid(fields: fields),
                        const SizedBox(height: 16),
                        const Divider(),
                      ],

                      // ── Description ────────────────────────
                      const SizedBox(height: 16),
                      Text('التفاصيل', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => setState(() => _descExpanded = !_descExpanded),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ad['description'] as String? ?? '',
                              style: Theme.of(context).textTheme.bodyLarge,
                              maxLines: _descExpanded ? null : 4,
                              overflow: _descExpanded ? null : TextOverflow.ellipsis,
                            ),
                            TextButton(
                              onPressed: () => setState(() => _descExpanded = !_descExpanded),
                              style: TextButton.styleFrom(padding: EdgeInsets.zero),
                              child: Text(_descExpanded ? 'أقل' : 'عرض المزيد'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Divider(),

                      // ── Seller Card ────────────────────────
                      const SizedBox(height: 16),
                      _SellerCard(
                        user: user,
                        onTap: () {
                          final sellerId = ad['user_id'] as String?;
                          if (sellerId != null) context.push('/seller/$sellerId');
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // ── Bottom Action Bar ──────────────────────────────
          bottomNavigationBar: _BottomActionBar(
            onCall: () => _contact('phone'),
            onWhatsapp: () => _contact('whatsapp'),
            isBusy: _isContacting,
          ),
        );
      },
    );
  }
}

class _CircleNavBtn extends StatelessWidget {
  const _CircleNavBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(6),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.4),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.bg});
  final String label;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      );
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.ad});
  final Map<String, dynamic> ad;

  @override
  Widget build(BuildContext context) {
    final priceType = ad['price_type'] as String? ?? 'fixed';
    final adType = ad['ad_type'] as String? ?? 'offering';
    final suffix = switch (priceType) {
      'per_hour' => ' / ${AppStrings.perHour}',
      'per_month' => ' / ${AppStrings.perMonth}',
      _ => '',
    };

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: adType == 'offering' ? AppColors.primary50 : AppColors.accent50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            adType == 'offering' ? AppStrings.offering : AppStrings.seeking,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: adType == 'offering' ? AppColors.primary600 : AppColors.accent600,
            ),
          ),
        ),
        const SizedBox(width: 10),
        if (priceType == 'free')
          const Text(
            AppStrings.free,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w900,
              fontSize: 22,
              color: AppColors.success,
            ),
          )
        else if (priceType == 'negotiable' || ad['price'] == null)
          const Text(
            AppStrings.negotiable,
            style: TextStyle(fontFamily: 'Cairo', color: AppColors.neutral500),
          )
        else
          Flexible(
            child: Text.rich(
              TextSpan(
                style: const TextStyle(fontFamily: 'Cairo'),
                children: [
                  TextSpan(
                    text: formatPrice(ad['price'], currency: ''),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary600,
                    ),
                  ),
                  TextSpan(
                    text: ' ${AppStrings.egp}$suffix',
                    style: const TextStyle(fontSize: 13, color: AppColors.neutral500),
                  ),
                ],
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }
}

class _DynamicFieldsGrid extends StatelessWidget {
  const _DynamicFieldsGrid({required this.fields});
  final List<Map<String, dynamic>> fields;

  @override
  Widget build(BuildContext context) {
    final visible = fields.where((f) {
      final value = f['value_text'] ?? f['value_number']?.toString() ?? '';
      return value.toString().isNotEmpty;
    });

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: visible.map((f) {
        final label = (f['category_fields'] as Map?)?['label_ar'] as String? ?? '';
        final value = f['value_text'] ?? f['value_number']?.toString() ?? '';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.neutral100,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.neutral200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelSmall),
              Text(value.toString(), style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({required this.user, required this.onTap});
  final Map<String, dynamic> user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = user['full_name'] as String? ?? 'مستخدم';
    final avatar = user['avatar_url'] as String?;
    final score = (user['trust_score'] as num?)?.toDouble() ?? 0;
    final isVerified = user['is_id_verified'] == true;
    final joined = user['created_at'] != null
        ? DateTime.tryParse(user['created_at'] as String)
        : null;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.neutral200),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.primary50,
              backgroundImage: avatar != null ? NetworkImage(avatar) : null,
              child: avatar == null
                  ? const Icon(Icons.person_rounded, color: AppColors.primary200, size: 26)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: Theme.of(context).textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isVerified) ...[const SizedBox(width: 6), const VerifiedBadge()],
                    ],
                  ),
                  Row(
                    children: [
                      ...List.generate(
                        5,
                        (i) => Icon(
                          i < score.round() ? Icons.star_rounded : Icons.star_border_rounded,
                          size: 14,
                          color: AppColors.accent500,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(score.toStringAsFixed(1), style: Theme.of(context).textTheme.labelSmall),
                      if (joined != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${AppStrings.memberSince} ${formatMonthYear(joined)}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.neutral400),
          ],
        ),
      ),
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.onCall,
    required this.onWhatsapp,
    required this.isBusy,
  });
  final VoidCallback onCall, onWhatsapp;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.neutral200)),
        boxShadow: [
          BoxShadow(
            color: AppColors.neutral900.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: isBusy ? null : onWhatsapp,
                icon: const Text('💬', style: TextStyle(fontSize: 16)),
                label: const Text('واتساب'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                  textStyle: const TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: isBusy ? null : onCall,
                icon: const Icon(Icons.phone_rounded, size: 18),
                label: const Text('اتصال'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportSheet extends ConsumerWidget {
  const _ReportSheet({required this.adId});
  final String adId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const reasons = [
      ('fraud', 'احتيال أو نصب'),
      ('duplicate', 'إعلان مكرر'),
      ('inappropriate', 'محتوى غير لائق'),
      ('wrong_category', 'قسم خاطئ'),
      ('spam', 'سبام'),
    ];

    return Container(
      padding: EdgeInsets.fromLTRB(24, 0, 24, MediaQuery.of(context).padding.bottom + 24),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 6,
              margin: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.neutral200,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          Text('الإبلاغ عن الإعلان', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          for (final reason in reasons)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(reason.$2, style: Theme.of(context).textTheme.bodyLarge),
              trailing: const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: AppColors.neutral400,
              ),
              onTap: () async {
                final uid = ref.read(currentUserIdProvider);
                if (uid == null) {
                  Navigator.pop(context);
                  context.push(AppRoutes.auth);
                  return;
                }
                try {
                  await ref.read(supabaseClientProvider).from('reports').insert({
                        'reporter_id': uid,
                        'target_type': 'ad',
                        'target_id': adId,
                        'reason': reason.$1,
                      });
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'تم إرسال البلاغ. شكراً لمساعدتك!',
                          style: TextStyle(fontFamily: 'Cairo'),
                        ),
                        backgroundColor: AppColors.success,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                } catch (_) {
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'تعذّر إرسال البلاغ. حاول مرة أخرى',
                          style: TextStyle(fontFamily: 'Cairo'),
                        ),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                }
              },
            ),
        ],
      ),
    );
  }
}
