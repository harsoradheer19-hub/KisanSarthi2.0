import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Keeps mobile layout exact on phones and centers cleanly inside a clean
/// phone-width frame on wide web/desktop viewports without duplicating the UI.
class ResponsiveShell extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ResponsiveShell({
    super.key,
    required this.child,
    this.maxWidth = 480,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    if (screenWidth <= maxWidth + 40) {
      return child;
    }

    return Container(
      color: AppColors.lightGreen.withOpacity(0.55),
      alignment: Alignment.center,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        decoration: const BoxDecoration(
          color: AppColors.secondaryBackground,
          border: Border.symmetric(
            vertical: BorderSide(color: AppColors.border, width: 1),
          ),
        ),
        child: child,
      ),
    );
  }
}
