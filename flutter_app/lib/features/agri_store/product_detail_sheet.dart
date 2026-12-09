import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/visual_thumbnails.dart';
import '../../models/store_product_model.dart';
import '../../providers/app_state.dart';
import 'checkout_sheet.dart';

class ProductDetailSheet {
  static Future<void> show(BuildContext context, AppState appState, StoreProduct product) async {
    bool adding = false;
    int quantity = 1;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollCtrl) => SingleChildScrollView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ProductThumbnail(
                      imageKey: product.imageKey,
                      category: product.category,
                      width: 88,
                      height: 102,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.lightGreen,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              product.category,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.darkGreen),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            product.name,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pack Size: ${product.packSize}',
                            style: const TextStyle(fontSize: 13, color: AppColors.secondaryText),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '₹${product.priceInr.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.darkGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _DetailBlock(label: 'Seller', value: product.sellerName),
                _DetailBlock(label: 'Manufacturer', value: '${product.manufacturer} (${product.brand})'),
                if (product.targetCrops.isNotEmpty)
                  _DetailBlock(label: 'Suitable Crops', value: product.targetCrops.join(', ')),
                const Divider(height: 22),
                const Text('Description', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(product.description, style: const TextStyle(fontSize: 13.5, height: 1.4)),
                const SizedBox(height: 14),
                const Text('Usage Instructions', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(product.usageInstructions, style: const TextStyle(fontSize: 13.5, height: 1.4)),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.precautionBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Precautions',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.warningOrange),
                      ),
                      const SizedBox(height: 4),
                      Text(product.precautions, style: const TextStyle(fontSize: 13, height: 1.35)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Quantity',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primaryText),
                    ),
                    Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.border),
                            borderRadius: BorderRadius.circular(10),
                            color: AppColors.secondaryBackground,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: quantity > 1 ? () => setSheetState(() => quantity--) : null,
                                icon: const Icon(Icons.remove_rounded, size: 18),
                                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                                padding: EdgeInsets.zero,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  '$quantity',
                                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                                ),
                              ),
                              IconButton(
                                onPressed: quantity < 99 ? () => setSheetState(() => quantity++) : null,
                                icon: const Icon(Icons.add_rounded, size: 18),
                                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                                padding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '₹${(product.priceInr * quantity).toStringAsFixed(0)}',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.darkGreen),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: adding
                            ? null
                            : () async {
                                setSheetState(() => adding = true);
                                try {
                                  await appState.api.addToCart(product.id, quantity: quantity);
                                  await appState.refreshCart();
                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('${product.name} added to your cart')),
                                    );
                                  }
                                } catch (e) {
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                                  }
                                } finally {
                                  if (ctx.mounted) setSheetState(() => adding = false);
                                }
                              },
                        icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                        label: Text(adding ? 'Adding...' : 'Add to Cart'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: adding
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                CheckoutSheet.show(
                                  context,
                                  appState,
                                  buyNowProduct: product,
                                  buyNowQuantity: quantity,
                                );
                              },
                        icon: const Icon(Icons.shopping_bag_rounded, size: 18),
                        label: const Text('Buy Now'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailBlock extends StatelessWidget {
  final String label;
  final String value;
  const _DetailBlock({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text('$label:', style: const TextStyle(fontSize: 13, color: AppColors.secondaryText)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
