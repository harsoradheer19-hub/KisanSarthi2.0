import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/visual_thumbnails.dart';
import '../../models/advisory_model.dart';
import '../../models/store_product_model.dart';
import '../../providers/app_state.dart';
import '../agri_store/product_detail_sheet.dart';

/// Ask Sarthi Stage 3: Products That May Help
class HelpfulProductsScreen extends StatelessWidget {
  final AppState appState;
  final String cropName;
  final List<RecommendedProduct> products;

  const HelpfulProductsScreen({
    super.key,
    required this.appState,
    required this.cropName,
    required this.products,
  });

  StoreProduct _toStoreProduct(RecommendedProduct p) {
    return StoreProduct(
      id: p.id,
      slug: p.id,
      name: p.name,
      category: p.category,
      brand: p.brand,
      sellerName: p.sellerName,
      manufacturer: p.manufacturer,
      packSize: p.packSize,
      priceInr: p.priceInr,
      targetCrops: [cropName],
      problemTags: const [],
      recommendationReason: p.recommendationReason,
      description: p.recommendationReason,
      usageInstructions: p.usageInstructions,
      precautions: p.precautions,
      imageKey: p.imageKey,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.secondaryBackground,
      body: SafeArea(
        child: Column(
          children: [
            const SubPageAppBar(
              title: 'Products That May Help',
              subtitle: 'Optional products relevant to your crop advisory.',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Column(
                  children: [
                    // Selected Crop Header Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.lightGreen,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          CropThumbnail(cropName: cropName, size: 42),
                          const SizedBox(width: 12),
                          Text(
                            cropName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (products.isEmpty)
                      EmptyStateCard(
                        icon: Icons.inventory_2_outlined,
                        title: 'No Specific Products Matched',
                        subtitle: 'Browse the Agri Store to search seeds, biofertilisers, and crop care items.',
                        actionLabel: 'Open Agri Store',
                        onAction: () {
                          appState.setTab(4);
                          Navigator.of(context).popUntil((route) => route.isFirst);
                        },
                      )
                    else
                      ...products.map((p) {
                        final storeProd = _toStoreProduct(p);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ProductThumbnail(imageKey: p.imageKey, category: p.category, width: 78, height: 90),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.name,
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primaryText,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          p.brand,
                                          style: const TextStyle(fontSize: 12.5, color: AppColors.secondaryText),
                                        ),
                                        Text(
                                          'Pack Size: ${p.packSize}',
                                          style: const TextStyle(fontSize: 12.5, color: AppColors.primaryText),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '₹${p.priceInr.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.darkGreen,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.storefront_outlined, size: 14, color: AppColors.primaryGreen),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                'Seller: ${p.sellerName}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.lightGreen.withOpacity(0.7),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.eco_rounded, size: 16, color: AppColors.primaryGreen),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: RichText(
                                        text: TextSpan(
                                          style: const TextStyle(fontSize: 12.5, color: AppColors.primaryText, height: 1.3),
                                          children: [
                                            const TextSpan(
                                              text: 'Why this product is recommended:\n',
                                              style: TextStyle(fontWeight: FontWeight.w700),
                                            ),
                                            TextSpan(text: p.recommendationReason),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () => ProductDetailSheet.show(context, appState, storeProd),
                                      child: const Text('View Product →'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => _showUsageDialog(context, p),
                                      child: const Text('View Usage Details'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),

                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.lightGreen,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.eco_rounded, size: 16, color: AppColors.primaryGreen),
                          SizedBox(width: 8),
                          Text(
                            'Better informed choices for healthier crops.',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.darkGreen),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: KisanBottomNav(
        currentIndex: appState.currentTabIndex,
        onTap: (idx) {
          appState.setTab(idx);
          Navigator.of(context).popUntil((route) => route.isFirst);
        },
      ),
    );
  }

  void _showUsageDialog(BuildContext context, RecommendedProduct p) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Manufacturer: ${p.manufacturer}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 10),
            const Text('Usage Instructions:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 4),
            Text(p.usageInstructions.isNotEmpty ? p.usageInstructions : 'Follow package label directions.',
                style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 10),
            const Text('Precautions:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.warningOrange)),
            const SizedBox(height: 4),
            Text(p.precautions.isNotEmpty ? p.precautions : 'Consult a local agricultural expert before mixing inputs.',
                style: const TextStyle(fontSize: 13)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }
}
