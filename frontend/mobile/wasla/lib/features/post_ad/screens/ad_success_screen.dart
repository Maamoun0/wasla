import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../shared/widgets/wasla_logo.dart' show PrimaryButton;

class AdSuccessScreen extends StatelessWidget {
  const AdSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (_) => context.go(AppRoutes.home),
      child: Scaffold(
        backgroundColor: AppColors.neutral50,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle_rounded, size: 88, color: AppColors.success),
                const SizedBox(height: 20),
                Text(AppStrings.publishedTitle,
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center),
                const SizedBox(height: 10),
                Text(AppStrings.publishedDesc,
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center),
                const SizedBox(height: 32),
                PrimaryButton(
                  label: AppStrings.goToMyAds,
                  onPressed: () => context.go(AppRoutes.myAds),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => context.go(AppRoutes.home),
                  child: const Text(AppStrings.goHome),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
