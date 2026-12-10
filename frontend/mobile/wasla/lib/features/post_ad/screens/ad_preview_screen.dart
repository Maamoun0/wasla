import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/providers/ads_provider.dart';
import '../../../shared/widgets/wasla_logo.dart' show PrimaryButton;
import '../../auth/providers/auth_provider.dart' show supabaseClientProvider;
import '../providers/post_ad_provider.dart';
import '../widgets/post_ad_step.dart';

class AdPreviewScreen extends ConsumerStatefulWidget {
  const AdPreviewScreen({super.key});

  @override
  ConsumerState<AdPreviewScreen> createState() => _AdPreviewScreenState();
}

class _AdPreviewScreenState extends ConsumerState<AdPreviewScreen> {
  bool _publishing = false;

  Future<void> _publish() async {
    if (_publishing) return; // يمنع النشر المزدوج بالضغط مرتين
    final draft = ref.read(postAdDraftProvider);
    setState(() => _publishing = true);
    try {
      final outcome = await publishAd(
        client: ref.read(supabaseClientProvider),
        draft: draft,
      );
      ref.read(lastPublishedAdProvider.notifier).state = outcome.adId;
      ref.invalidate(myAdsProvider);
      ref.read(postAdDraftProvider.notifier).reset();
      if (!mounted) return;
      if (outcome.failedPhotos > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${outcome.failedPhotos} صورة ماترفعتش. تقدر تضيفها بعدين')),
        );
      }
      context.go(AppRoutes.postSuccess);
    } catch (_) {
      if (!mounted) return;
      setState(() => _publishing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.errorPublish)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(postAdDraftProvider);
    if (!d.isReadyToPublish) {
      return PostAdStep(
        title: AppStrings.preview,
        step: 4,
        child: StepNeedsCategory(onPick: () => context.go(AppRoutes.postCategory)),
      );
    }

    final price = d.priceType == 'free'
        ? AppStrings.free
        : (d.price == null ? AppStrings.negotiable : formatPrice(d.price));

    return PostAdStep(
      title: AppStrings.preview,
      step: 4,
      bottom: PrimaryButton(
        label: _publishing ? AppStrings.publishing : AppStrings.publishNow,
        isLoading: _publishing,
        onPressed: _publish,
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (d.photos.isNotEmpty)
            SizedBox(
              height: 110,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: d.photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: FutureBuilder(
                    future: d.photos[i].readAsBytes(),
                    builder: (_, s) => s.hasData
                        ? Image.memory(s.data!, width: 110, height: 110, fit: BoxFit.cover, cacheWidth: 300)
                        : Container(width: 110, color: AppColors.neutral100),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(d.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(price,
              style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: AppColors.primary600)),
          const SizedBox(height: 12),
          _Row(Icons.category_outlined, d.categoryNameAr ?? ''),
          _Row(Icons.place_outlined,
              [d.cityNameAr, d.districtNameAr].whereType<String>().join('، ')),
          _Row(Icons.swap_horiz_rounded, d.adType == 'seeking' ? AppStrings.seeking : AppStrings.offering),
          const Divider(height: 28),
          Text(d.description, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.infoBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(AppStrings.adPendingDesc,
                style: TextStyle(fontFamily: 'Cairo', fontSize: 12, color: AppColors.info)),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Icon(icon, size: 18, color: AppColors.neutral500),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
      ]),
    );
  }
}
