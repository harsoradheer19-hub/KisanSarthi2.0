import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/visual_thumbnails.dart';
import '../../models/store_product_model.dart';
import '../../providers/app_state.dart';
import 'checkout_sheet.dart';
import 'product_detail_sheet.dart';

class AgriStoreScreen extends StatefulWidget {
  final AppState appState;
  const AgriStoreScreen({super.key, required this.appState});

  @override
  State<AgriStoreScreen> createState() => _AgriStoreScreenState();
}

class _AgriStoreScreenState extends State<AgriStoreScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedCategory = 'All';
  String? _selectedCropFilter;

  List<StoreProduct> _allProducts = [];
  List<StoreProduct> _recommendedProducts = [];
  bool _loading = true;
  String? _error;

  static const Map<String, IconData> _categoryIcons = {
    'Seeds': Icons.spa_outlined,
    'Fertilisers': Icons.water_drop_outlined,
    'Pesticides': Icons.science_outlined,
    'Fungicides': Icons.shield_outlined,
    'Biofertilisers': Icons.eco_outlined,
    'Equipment': Icons.agriculture_outlined,
  };

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.appState.api.listProducts(
          category: _selectedCategory,
          search: _searchCtrl.text,
          crop: _selectedCropFilter,
        ),
        widget.appState.api.listProducts(recommended: true),
      ]);
      if (!mounted) return;
      setState(() {
        _allProducts = results[0];
        _recommendedProducts = results[1];
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openCartSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => AnimatedBuilder(
        animation: widget.appState,
        builder: (_, __) {
          final items = widget.appState.cartItems;
          final total = items.fold<double>(
            0,
            (sum, i) => sum + ((i.product?.priceInr ?? 0) * i.quantity),
          );
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Your Agri Cart', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        OrdersHistorySheet.show(context, widget.appState);
                      },
                      icon: const Icon(Icons.receipt_long_rounded, size: 17),
                      label: const Text('My Orders'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No products added yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.secondaryText),
                    ),
                  )
                else ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const Divider(),
                      itemBuilder: (_, idx) {
                        final item = items[idx];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(item.product?.name ?? 'Product', style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('Qty: ${item.quantity} • ₹${(item.product?.priceInr ?? 0).toStringAsFixed(0)}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.errorRed),
                            onPressed: () async {
                              await widget.appState.api.removeFromCart(item.id);
                              await widget.appState.refreshCart();
                            },
                          ),
                        );
                      },
                    ),
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Estimated Total', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      Text(
                        '₹${total.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.darkGreen),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      CheckoutSheet.show(context, widget.appState, fromCart: true);
                    },
                    icon: const Icon(Icons.shopping_bag_rounded, size: 19),
                    label: Text('Proceed to Buy • ₹${total.toStringAsFixed(0)}'),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Filter by Crop', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All Crops'),
                  selected: _selectedCropFilter == null,
                  onSelected: (_) {
                    Navigator.pop(ctx);
                    setState(() => _selectedCropFilter = null);
                    _loadProducts();
                  },
                ),
                ...AppConstants.registeredCropChoices.map((c) => ChoiceChip(
                      label: Text(c),
                      selected: _selectedCropFilter == c,
                      onSelected: (_) {
                        Navigator.pop(ctx);
                        setState(() => _selectedCropFilter = c);
                        _loadProducts();
                      },
                    )),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryCropName = widget.appState.crops.isNotEmpty
        ? widget.appState.crops.first.cropName
        : 'Cotton';

    return RefreshIndicator(
      color: AppColors.primaryGreen,
      onRefresh: _loadProducts,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KisanBrandAppBar(
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () => OrdersHistorySheet.show(context, widget.appState),
                    icon: const Icon(Icons.receipt_long_outlined, color: AppColors.primaryText, size: 25),
                    tooltip: 'My Orders',
                  ),
                  InkWell(
                    onTap: _openCartSheet,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(Icons.shopping_cart_outlined, color: AppColors.primaryText, size: 28),
                          if (widget.appState.cartCount > 0)
                            Positioned(
                              right: -4,
                              top: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryGreen,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '${widget.appState.cartCount}',
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Agri Store',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Quality essentials for better farming.',
                    style: TextStyle(fontSize: 13.5, color: AppColors.secondaryText),
                  ),
                  const SizedBox(height: 14),

                  // Search Bar with Filter Icon
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 14),
                        const Icon(Icons.search_rounded, color: AppColors.secondaryText, size: 21),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onSubmitted: (_) => _loadProducts(),
                            decoration: const InputDecoration(
                              hintText: 'Search seeds, fertilisers, pesticides...',
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                            ),
                          ),
                        ),
                        Container(width: 1, height: 24, color: AppColors.divider),
                        IconButton(
                          onPressed: _openFilterSheet,
                          icon: const Icon(Icons.tune_rounded, color: AppColors.primaryText, size: 20),
                          tooltip: 'Filter by crop',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Shop by Category
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Shop by Category',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          setState(() {
                            _selectedCategory = 'All';
                            _selectedCropFilter = null;
                          });
                          _loadProducts();
                        },
                        child: const Text(
                          'See All →',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.darkGreen),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 82,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: AppConstants.storeCategories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final cat = AppConstants.storeCategories[idx];
                        final active = _selectedCategory == cat;
                        return InkWell(
                          onTap: () {
                            setState(() => _selectedCategory = active ? 'All' : cat);
                            _loadProducts();
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 78,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: active ? AppColors.lightGreen : AppColors.background,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: active ? AppColors.primaryGreen : AppColors.border,
                                width: active ? 1.5 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _categoryIcons[cat] ?? Icons.inventory_2_outlined,
                                  color: AppColors.primaryGreen,
                                  size: 26,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  cat,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 18),

                  if (_error != null) ...[
                    InfoBannerCard.error(title: 'Store Unavailable', message: _error!, onRetry: _loadProducts),
                    const SizedBox(height: 12),
                  ],

                  // Recommended for Your Crops
                  const Text(
                    'Recommended for Your Crops',
                    style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Products selected based on your registered crops.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.secondaryText),
                  ),
                  const SizedBox(height: 12),

                  if (_loading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(color: AppColors.primaryGreen),
                      ),
                    )
                  else ...[
                    if (_recommendedProducts.isNotEmpty)
                      SizedBox(
                        height: 248,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _recommendedProducts.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                          itemBuilder: (_, idx) => _StoreGridCard(
                            product: _recommendedProducts[idx],
                            onView: () => ProductDetailSheet.show(
                              context,
                              widget.appState,
                              _recommendedProducts[idx],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),

                    // Transparent Info Banner (no fake verification claims)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.lightGreen,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Product Transparency',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                          ),
                          SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _TrustColumn(
                                  icon: Icons.storefront_outlined,
                                  label: 'Seller &\nManufacturer',
                                ),
                              ),
                              Expanded(
                                child: _TrustColumn(
                                  icon: Icons.description_outlined,
                                  label: 'Usage & Pack\nSpecifications',
                                ),
                              ),
                              Expanded(
                                child: _TrustColumn(
                                  icon: Icons.currency_rupee_rounded,
                                  label: 'Transparent\nPricing',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Filtered / Crop-based Catalog List
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              const Text(
                                'Catalog',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.lightGreen,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _selectedCropFilter ?? (_selectedCategory == 'All' ? primaryCropName : _selectedCategory),
                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.darkGreen),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_selectedCategory != 'All' || _selectedCropFilter != null || _searchCtrl.text.isNotEmpty)
                          TextButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {
                                _selectedCategory = 'All';
                                _selectedCropFilter = null;
                              });
                              _loadProducts();
                            },
                            child: const Text('Reset'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_allProducts.isEmpty)
                      const EmptyStateCard(
                        icon: Icons.search_off_rounded,
                        title: 'No Matching Products',
                        subtitle: 'Try another search term or clear your category filter.',
                      )
                    else
                      ..._allProducts.map((p) => _StoreListCard(
                            product: p,
                            onView: () => ProductDetailSheet.show(context, widget.appState, p),
                          )),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoreGridCard extends StatelessWidget {
  final StoreProduct product;
  final VoidCallback onView;
  const _StoreGridCard({required this.product, required this.onView});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 158,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: ProductThumbnail(
              imageKey: product.imageKey,
              category: product.category,
              width: 120,
              height: 76,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            product.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.15),
          ),
          const SizedBox(height: 2),
          Text(
            product.brand,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
          ),
          Text(
            'Pack Size: ${product.packSize}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, color: AppColors.primaryText),
          ),
          const Spacer(),
          Text(
            '₹${product.priceInr.toStringAsFixed(0)}',
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.darkGreen),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            height: 32,
            child: ElevatedButton(
              onPressed: onView,
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size.fromHeight(32),
                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              child: const Text('View Product →'),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreListCard extends StatelessWidget {
  final StoreProduct product;
  final VoidCallback onView;
  const _StoreListCard({required this.product, required this.onView});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          ProductThumbnail(imageKey: product.imageKey, category: product.category, width: 64, height: 74),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                Text(
                  '${product.brand} • ${product.packSize}',
                  style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                ),
                Text(
                  'Seller: ${product.sellerName}',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
                ),
                const SizedBox(height: 4),
                Text(
                  '₹${product.priceInr.toStringAsFixed(0)}',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.darkGreen),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onView,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(96, 36),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            child: const Text('View →'),
          ),
        ],
      ),
    );
  }
}

class _TrustColumn extends StatelessWidget {
  final IconData icon;
  final String label;
  const _TrustColumn({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.darkGreen),
        const SizedBox(width: 6),
        Expanded(
          child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, height: 1.2)),
        ),
      ],
    );
  }
}
