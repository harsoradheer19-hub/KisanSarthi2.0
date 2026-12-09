import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Clean visual thumbnail for registered crop cards and analytics headers.
/// Note: Never used inside text-only crop selectors.
class CropThumbnail extends StatelessWidget {
  final String cropName;
  final double size;

  const CropThumbnail({super.key, required this.cropName, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final key = cropName.toLowerCase();
    IconData icon = Icons.eco_rounded;
    Color bg = AppColors.lightGreen;
    Color fg = AppColors.darkGreen;

    if (key.contains('rice') || key.contains('wheat') || key.contains('maize')) {
      icon = Icons.grass_rounded;
      bg = const Color(0xFFEDF6E8);
      fg = AppColors.primaryGreen;
    } else if (key.contains('tomato') || key.contains('onion')) {
      icon = Icons.spa_rounded;
      bg = AppColors.subtleCream;
      fg = AppColors.warningOrange;
    } else if (key.contains('cotton') || key.contains('soybean') || key.contains('groundnut')) {
      icon = Icons.local_florist_rounded;
      bg = AppColors.lightGreen;
      fg = AppColors.darkGreen;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: fg, size: size * 0.45),
          const SizedBox(height: 2),
          Text(
            cropName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: size * 0.14,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean product package visual for Agri Store and Ask Sarthi product cards.
class ProductThumbnail extends StatelessWidget {
  final String imageKey;
  final String category;
  final double width;
  final double height;

  const ProductThumbnail({
    super.key,
    required this.imageKey,
    required this.category,
    this.width = 76,
    this.height = 88,
  });

  @override
  Widget build(BuildContext context) {
    IconData icon = Icons.inventory_2_outlined;
    Color accent = AppColors.primaryGreen;
    Color bg = AppColors.secondaryBackground;

    final cat = category.toLowerCase();
    if (cat.contains('seed')) {
      icon = Icons.spa_outlined;
      bg = AppColors.lightGreen;
    } else if (cat.contains('bio')) {
      icon = Icons.eco_outlined;
      bg = const Color(0xFFEDF5EA);
    } else if (cat.contains('pesticide')) {
      icon = Icons.shield_outlined;
      bg = AppColors.subtleCream;
      accent = AppColors.darkGreen;
    } else if (cat.contains('fungicide')) {
      icon = Icons.verified_user_outlined;
      bg = AppColors.lightGreen;
    } else if (cat.contains('fertiliser')) {
      icon = Icons.water_drop_outlined;
      bg = AppColors.secondaryBackground;
    } else if (cat.contains('equipment')) {
      icon = Icons.agriculture_outlined;
      bg = AppColors.lightGreen;
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: AppColors.background,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accent, size: 24),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.darkGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
