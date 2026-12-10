import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../shared/providers/ads_provider.dart';
import '../../../shared/widgets/wasla_logo.dart' show PrimaryButton;
import '../providers/post_ad_provider.dart';
import '../widgets/post_ad_step.dart';

class LocationPriceScreen extends ConsumerStatefulWidget {
  const LocationPriceScreen({super.key});

  @override
  ConsumerState<LocationPriceScreen> createState() => _LocationPriceScreenState();
}

class _LocationPriceScreenState extends ConsumerState<LocationPriceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _priceCtrl = TextEditingController();
  int? _cityId;
  String? _cityName;
  int? _districtId;
  String? _districtName;
  String _priceType = 'fixed';
  bool _init = false;

  static const _priceTypes = {
    'fixed': AppStrings.fixedPrice,
    'negotiable': AppStrings.negotiablePrice,
    'free': AppStrings.freePrice,
    'per_hour': AppStrings.perHourPrice,
    'per_month': AppStrings.perMonthPrice,
  };

  @override
  void dispose() {
    _priceCtrl.dispose();
    super.dispose();
  }

  bool get _needsAmount => _priceType != 'free';

  void _next() {
    if (_cityId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختار المدينة')),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final amount = _needsAmount ? double.tryParse(_priceCtrl.text.trim()) : null;
    final n = ref.read(postAdDraftProvider.notifier);
    n.setLocation(
      cityId: _cityId!,
      cityNameAr: _cityName,
      districtId: _districtId,
      districtNameAr: _districtName,
    );
    n.setPrice(price: _priceType == 'free' ? 0 : amount, priceType: _priceType);
    context.push(AppRoutes.postPreview);
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(postAdDraftProvider);
    if (!draft.hasCategory) {
      return PostAdStep(
        title: AppStrings.locationPrice,
        step: 3,
        child: StepNeedsCategory(onPick: () => context.go(AppRoutes.postCategory)),
      );
    }
    if (!_init) {
      _init = true;
      _cityId = draft.cityId;
      _cityName = draft.cityNameAr;
      _districtId = draft.districtId;
      _districtName = draft.districtNameAr;
      _priceType = draft.priceType;
      if (draft.price != null && draft.price! > 0) {
        _priceCtrl.text = draft.price!.toStringAsFixed(draft.price! % 1 == 0 ? 0 : 2);
      }
    }

    final cities = ref.watch(citiesProvider);
    final districts = _cityId == null ? null : ref.watch(districtsProvider(_cityId!));

    return PostAdStep(
      title: AppStrings.locationPrice,
      step: 3,
      bottom: PrimaryButton(label: AppStrings.nextStep, onPressed: _next),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            cities.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => TextButton(
                onPressed: () => ref.invalidate(citiesProvider),
                child: const Text('تعذّر تحميل المدن. جرّب تاني'),
              ),
              data: (list) => DropdownButtonFormField<int>(
                value: list.any((c) => c['id'] == _cityId) ? _cityId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: AppStrings.chooseCity),
                items: [
                  for (final c in list)
                    DropdownMenuItem(
                      value: c['id'] as int,
                      child: Text(c['name_ar'] as String? ?? ''),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _cityId = v;
                  _cityName = list.firstWhere((c) => c['id'] == v)['name_ar'] as String?;
                  _districtId = null;
                  _districtName = null;
                }),
              ),
            ),
            const SizedBox(height: 14),
            if (districts != null)
              districts.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => const SizedBox(),
                data: (list) => list.isEmpty
                    ? const SizedBox()
                    : DropdownButtonFormField<int>(
                        value: list.any((d) => d['id'] == _districtId) ? _districtId : null,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: AppStrings.chooseDistrict),
                        items: [
                          for (final d in list)
                            DropdownMenuItem(
                              value: d['id'] as int,
                              child: Text(d['name_ar'] as String? ?? ''),
                            ),
                        ],
                        onChanged: (v) => setState(() {
                          _districtId = v;
                          _districtName = list.firstWhere((d) => d['id'] == v)['name_ar'] as String?;
                        }),
                      ),
              ),
            const SizedBox(height: 24),
            Text(AppStrings.priceTypeLabel, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in _priceTypes.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _priceType == e.key,
                    selectedColor: AppColors.primary600,
                    labelStyle: TextStyle(
                      fontFamily: 'Cairo',
                      color: _priceType == e.key ? Colors.white : AppColors.neutral700,
                    ),
                    onSelected: (_) => setState(() => _priceType = e.key),
                  ),
              ],
            ),
            if (_needsAmount) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(
                  labelText: AppStrings.priceLabel,
                  suffixText: AppStrings.egp,
                ),
                validator: (v) {
                  if (_priceType == 'negotiable' && (v == null || v.trim().isEmpty)) return null;
                  final n = double.tryParse((v ?? '').trim());
                  if (n == null || n <= 0) return 'اكتب سعر صحيح';
                  return null;
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
