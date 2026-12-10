import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../shared/widgets/wasla_logo.dart' show PrimaryButton;
import '../providers/post_ad_provider.dart';
import '../widgets/post_ad_step.dart';

class AddPhotosScreen extends ConsumerStatefulWidget {
  const AddPhotosScreen({super.key});

  @override
  ConsumerState<AddPhotosScreen> createState() => _AddPhotosScreenState();
}

class _AddPhotosScreenState extends ConsumerState<AddPhotosScreen> {
  final _picker = ImagePicker();
  late List<XFile> _photos;
  bool _init = false;

  Future<void> _pick() async {
    final room = AppConfig.maxPhotosPerAd - _photos.length;
    if (room <= 0) return;
    try {
      final picked = await _picker.pickMultiImage(
        imageQuality: 80,
        maxWidth: 1600,
        limit: room,
      );
      if (picked.isEmpty) return;
      setState(() => _photos = [..._photos, ...picked].take(AppConfig.maxPhotosPerAd).toList());
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر فتح الصور. اتأكد من إذن الوصول للصور')),
      );
    }
  }

  void _next() {
    ref.read(postAdDraftProvider.notifier).setPhotos(_photos);
    context.push(AppRoutes.postLocation);
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(postAdDraftProvider);
    if (!draft.hasCategory) {
      return PostAdStep(
        title: AppStrings.addPhotos,
        step: 2,
        child: StepNeedsCategory(onPick: () => context.go(AppRoutes.postCategory)),
      );
    }
    if (!_init) {
      _init = true;
      _photos = List.of(draft.photos);
    }

    return PostAdStep(
      title: AppStrings.addPhotos,
      step: 2,
      bottom: PrimaryButton(
        label: _photos.isEmpty ? 'تخطي' : AppStrings.nextStep,
        onPressed: _next,
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(AppStrings.photosHint, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: _photos.length < AppConfig.maxPhotosPerAd ? _photos.length + 1 : _photos.length,
            itemBuilder: (_, i) {
              if (i == _photos.length) {
                return InkWell(
                  onTap: _pick,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.neutral300),
                    ),
                    child: const Icon(Icons.add_a_photo_outlined, color: AppColors.primary600, size: 30),
                  ),
                );
              }
              return _Thumb(
                file: _photos[i],
                isPrimary: i == 0,
                onRemove: () => setState(() => _photos = [..._photos]..removeAt(i)),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.file, required this.isPrimary, required this.onRemove});
  final XFile file;
  final bool isPrimary;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: FutureBuilder<Uint8List>(
            future: file.readAsBytes(),
            builder: (_, snap) => snap.hasData
                ? Image.memory(snap.data!, fit: BoxFit.cover, cacheWidth: 400)
                : Container(color: AppColors.neutral100),
          ),
        ),
        if (isPrimary)
          Positioned(
            bottom: 4,
            right: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primary600,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text('رئيسية',
                  style: TextStyle(color: Colors.white, fontSize: 10, fontFamily: 'Cairo')),
            ),
          ),
        Positioned(
          top: 4,
          left: 4,
          child: InkWell(
            onTap: onRemove,
            child: const CircleAvatar(
              radius: 12,
              backgroundColor: Colors.black54,
              child: Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
