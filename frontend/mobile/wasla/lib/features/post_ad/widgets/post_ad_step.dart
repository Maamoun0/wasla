import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

/// إطار مشترك لخطوات نشر الإعلان: شريط تقدّم + زر أساسي أسفل الشاشة.
class PostAdStep extends StatelessWidget {
  const PostAdStep({
    super.key,
    required this.title,
    required this.step,
    required this.child,
    this.bottom,
  });

  static const int totalSteps = 5;

  final String title;
  final int step;
  final Widget child;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral50,
      appBar: AppBar(
        title: Text(title),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: step / totalSteps,
            backgroundColor: AppColors.neutral100,
            color: AppColors.primary600,
            minHeight: 4,
          ),
        ),
      ),
      body: child,
      bottomNavigationBar: bottom == null
          ? null
          : Container(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(context).padding.bottom + 12,
              ),
              decoration: BoxDecoration(
                color: AppColors.white,
                border: Border(top: BorderSide(color: AppColors.neutral200)),
              ),
              child: bottom,
            ),
    );
  }
}

/// رسالة بتظهر لو حد فتح خطوة من غير ما يختار قسم.
class StepNeedsCategory extends StatelessWidget {
  const StepNeedsCategory({super.key, required this.onPick});

  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.category_outlined, size: 64, color: AppColors.neutral300),
            const SizedBox(height: 16),
            Text(
              'اختار القسم الأول',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'محتاج تحدد قسم الإعلان قبل باقي الخطوات',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: onPick, child: const Text('اختار القسم')),
          ],
        ),
      ),
    );
  }
}
