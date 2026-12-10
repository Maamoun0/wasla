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

class AdFormScreen extends ConsumerStatefulWidget {
  const AdFormScreen({super.key});

  @override
  ConsumerState<AdFormScreen> createState() => _AdFormScreenState();
}

class _AdFormScreenState extends ConsumerState<AdFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  final Map<int, TextEditingController> _textCtrls = {};
  final Map<int, String?> _selectValues = {};
  final Map<int, bool> _boolValues = {};

  String _adType = 'offering';
  bool _initialised = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrlFor(int fieldId, [String initial = '']) {
    return _textCtrls.putIfAbsent(fieldId, () => TextEditingController(text: initial));
  }

  void _next(List<Map<String, dynamic>> fields) {
    if (!_formKey.currentState!.validate()) return;

    final values = <int, Map<String, dynamic>>{};
    for (final field in fields) {
      final id = field['id'] as int;
      final type = field['field_type'] as String? ?? 'text';
      final label = field['label_ar'] as String? ?? '';

      if (type == 'boolean') {
        if (_boolValues[id] == true) {
          values[id] = {'value_boolean': true};
        }
        continue;
      }

      if (type == 'select') {
        final v = _selectValues[id];
        if (v != null && v.isNotEmpty) values[id] = {'value_text': v};
        if ((v == null || v.isEmpty) && field['is_required'] == true) {
          _snack('اختار $label');
          return;
        }
        continue;
      }

      final raw = _ctrlFor(id).text.trim();
      if (raw.isEmpty) {
        if (field['is_required'] == true) {
          _snack('$label مطلوب');
          return;
        }
        continue;
      }

      if (type == 'number' || type == 'range') {
        final n = num.tryParse(raw);
        if (n == null) {
          _snack('$label لازم يكون رقم');
          return;
        }
        values[id] = {'value_number': n};
      } else {
        values[id] = {'value_text': raw};
      }
    }

    ref.read(postAdDraftProvider.notifier).setDetails(
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          adType: _adType,
          fieldValues: values,
        );

    context.push(AppRoutes.postPhotos);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(postAdDraftProvider);

    if (!draft.hasCategory) {
      return PostAdStep(
        title: AppStrings.adDetails,
        step: 1,
        child: StepNeedsCategory(onPick: () => context.go(AppRoutes.postCategory)),
      );
    }

    if (!_initialised) {
      _initialised = true;
      _titleCtrl.text = draft.title;
      _descCtrl.text = draft.description;
      _adType = draft.adType;
    }

    final fieldsAsync = ref.watch(categoryFieldsProvider(draft.categoryId!));

    return PostAdStep(
      title: AppStrings.adDetails,
      step: 1,
      bottom: PrimaryButton(
        label: AppStrings.nextStep,
        onPressed: () => _next(fieldsAsync.valueOrNull ?? const []),
      ),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          children: [
            if (draft.categoryNameAr != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'القسم: ${draft.categoryNameAr}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),

            // ── Ad type ─────────────────────────────────────
            Text(AppStrings.adTypeLabel, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _TypeChip(
                    label: AppStrings.offering,
                    selected: _adType == 'offering',
                    onTap: () => setState(() => _adType = 'offering'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TypeChip(
                    label: AppStrings.seeking,
                    selected: _adType == 'seeking',
                    onTap: () => setState(() => _adType = 'seeking'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            TextFormField(
              controller: _titleCtrl,
              maxLength: AppConfig.maxTitleChars,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: AppStrings.adTitle,
                hintText: AppStrings.adTitleHint,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return AppStrings.errorRequired;
                if (v.trim().length < 6) return 'العنوان قصير جداً';
                return null;
              },
            ),
            const SizedBox(height: 8),

            TextFormField(
              controller: _descCtrl,
              minLines: 5,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: AppStrings.adDescription,
                hintText: AppStrings.adDescriptionHint,
                alignLabelWithHint: true,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return AppStrings.errorRequired;
                if (v.trim().length < 20) return 'اكتب تفاصيل أكثر (20 حرف على الأقل)';
                return null;
              },
            ),

            // ── Dynamic fields ──────────────────────────────
            fieldsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const SizedBox(),
              data: (fields) {
                if (fields.isEmpty) return const SizedBox();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),
                    Text(
                      'تفاصيل إضافية',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    for (final field in fields) _buildField(field),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField(Map<String, dynamic> field) {
    final id = field['id'] as int;
    final type = field['field_type'] as String? ?? 'text';
    final label = field['label_ar'] as String? ?? '';
    final required = field['is_required'] == true;

    if (type == 'boolean') {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: const TextStyle(fontFamily: 'Cairo', fontSize: 14)),
        value: _boolValues[id] ?? false,
        activeColor: AppColors.primary600,
        onChanged: (v) => setState(() => _boolValues[id] = v),
      );
    }

    if (type == 'select') {
      final options = (field['options'] as List?)?.map((e) => e.toString()).toList() ?? const [];
      if (options.isEmpty) return const SizedBox();
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<String>(
          value: _selectValues[id],
          isExpanded: true,
          decoration: InputDecoration(
            labelText: required ? '$label *' : label,
          ),
          items: [
            for (final o in options)
              DropdownMenuItem(value: o, child: Text(o, style: const TextStyle(fontFamily: 'Cairo'))),
          ],
          onChanged: (v) => setState(() => _selectValues[id] = v),
          validator: (v) => (required && (v == null || v.isEmpty)) ? AppStrings.errorRequired : null,
        ),
      );
    }

    final isNumber = type == 'number' || type == 'range';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: _ctrlFor(id),
        keyboardType: isNumber ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        inputFormatters: isNumber
            ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
            : null,
        decoration: InputDecoration(labelText: required ? '$label *' : label),
        validator: (v) {
          if (required && (v == null || v.trim().isEmpty)) return AppStrings.errorRequired;
          if (isNumber && v != null && v.trim().isNotEmpty && num.tryParse(v.trim()) == null) {
            return 'لازم يكون رقم';
          }
          return null;
        },
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary600 : AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary600 : AppColors.neutral200,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: selected ? Colors.white : AppColors.neutral700,
          ),
        ),
      ),
    );
  }
}
