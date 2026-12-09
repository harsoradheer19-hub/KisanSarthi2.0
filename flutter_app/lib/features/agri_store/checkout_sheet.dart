import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/store_product_model.dart';
import '../../providers/app_state.dart';

class _CheckoutLine {
  final String productId;
  final String name;
  final String packSize;
  final String sellerName;
  final double unitPrice;
  final int quantity;

  const _CheckoutLine({
    required this.productId,
    required this.name,
    required this.packSize,
    required this.sellerName,
    required this.unitPrice,
    required this.quantity,
  });

  double get lineTotal => unitPrice * quantity;
}

class CheckoutSheet {
  static Future<void> show(
    BuildContext context,
    AppState appState, {
    StoreProduct? buyNowProduct,
    int buyNowQuantity = 1,
    bool fromCart = false,
  }) async {
    final profile = appState.profile;
    final formKey = GlobalKey<FormState>();

    final nameCtrl = TextEditingController(text: profile?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: profile?.phone ?? '');
    final defaultAddr = [
      if ((profile?.village ?? '').trim().isNotEmpty) profile!.village.trim(),
      if ((profile?.district ?? '').trim().isNotEmpty) profile!.district.trim(),
      if ((profile?.state ?? '').trim().isNotEmpty) profile!.state.trim(),
    ].join(', ');
    final addressCtrl = TextEditingController(text: defaultAddr);
    final districtCtrl = TextEditingController(text: profile?.district ?? '');
    final stateCtrl = TextEditingController(text: profile?.state ?? '');
    final notesCtrl = TextEditingController();

    final lines = <_CheckoutLine>[
      if (buyNowProduct != null)
        _CheckoutLine(
          productId: buyNowProduct.id,
          name: buyNowProduct.name,
          packSize: buyNowProduct.packSize,
          sellerName: buyNowProduct.sellerName,
          unitPrice: buyNowProduct.priceInr,
          quantity: buyNowQuantity,
        )
      else
        for (final item in appState.cartItems)
          if (item.product != null)
            _CheckoutLine(
              productId: item.productId,
              name: item.product!.name,
              packSize: item.product!.packSize,
              sellerName: item.product!.sellerName,
              unitPrice: item.product!.priceInr,
              quantity: item.quantity,
            ),
    ];

    if (lines.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No products selected to order.')),
        );
      }
      return;
    }

    final total = lines.fold<double>(0, (sum, l) => sum + l.lineTotal);
    String paymentMethod = 'cash_on_delivery';
    bool submitting = false;
    String? submitError;
    AgriOrder? placedOrder;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

          if (placedOrder != null) {
            final order = placedOrder!;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: 80,
                    height: 80,
                    decoration: const BoxDecoration(
                      color: AppColors.lightGreen,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_rounded, color: AppColors.darkGreen, size: 46),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Order Placed Successfully!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkGreen,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your order request has been recorded. Payment method: ${order.paymentLabel}.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13.5, color: AppColors.secondaryText, height: 1.35),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryBackground,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Order ID', style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText)),
                                Text(
                                  order.orderCode,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.lightGreen,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                order.statusLabel,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${order.items.length} ${order.items.length == 1 ? 'item' : 'items'}',
                              style: const TextStyle(fontSize: 13, color: AppColors.secondaryText),
                            ),
                            Text(
                              '₹${order.totalAmount.toStringAsFixed(0)}',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.darkGreen),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            OrdersHistorySheet.show(context, appState);
                          },
                          icon: const Icon(Icons.receipt_long_rounded, size: 18),
                          label: const Text('My Orders'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Done'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }

          return DraggableScrollableSheet(
            initialChildSize: 0.86,
            minChildSize: 0.55,
            maxChildSize: 0.94,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: SingleChildScrollView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppColors.lightGreen,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.shopping_bag_outlined, color: AppColors.darkGreen, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Confirm Your Order',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                                ),
                                Text(
                                  fromCart ? 'Cart Checkout' : 'Direct Buy Now',
                                  style: const TextStyle(fontSize: 12.5, color: AppColors.secondaryText),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Order Summary
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryBackground,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Order Items',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.primaryText),
                            ),
                            const SizedBox(height: 8),
                            for (final line in lines) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${line.name} (${line.packSize}) × ${line.quantity}',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  Text(
                                    '₹${line.lineTotal.toStringAsFixed(0)}',
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.primaryText),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                            ],
                            const Divider(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Total Payable', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                                Text(
                                  '₹${total.toStringAsFixed(0)}',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.darkGreen),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Delivery Details
                      const Text(
                        'Delivery & Contact Details',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.primaryText),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Full Name *',
                          prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                        ),
                        validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Mobile Number *',
                          prefixIcon: Icon(Icons.phone_outlined, size: 19),
                        ),
                        validator: (v) {
                          final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                          return digits.length < 10 ? 'Enter a valid 10-digit mobile number' : null;
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: addressCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Village / Delivery Address *',
                          hintText: 'House/Plot, Village, Taluka, Pincode',
                          prefixIcon: Icon(Icons.location_on_outlined, size: 19),
                        ),
                        validator: (v) => (v == null || v.trim().length < 4) ? 'Enter delivery address' : null,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: districtCtrl,
                              decoration: const InputDecoration(labelText: 'District'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: stateCtrl,
                              decoration: const InputDecoration(labelText: 'State'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Payment Method
                      const Text(
                        'Payment Option',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.primaryText),
                      ),
                      const SizedBox(height: 8),
                      _PaymentOptionTile(
                        title: 'Cash on Delivery',
                        subtitle: 'Pay directly when products arrive at your farm/village.',
                        icon: Icons.payments_outlined,
                        selected: paymentMethod == 'cash_on_delivery',
                        onTap: () => setSheetState(() => paymentMethod = 'cash_on_delivery'),
                      ),
                      const SizedBox(height: 8),
                      _PaymentOptionTile(
                        title: 'Pay at Seller Store',
                        subtitle: 'Reserve items now and pay upon pickup at the seller counter.',
                        icon: Icons.storefront_outlined,
                        selected: paymentMethod == 'pay_at_store',
                        onTap: () => setSheetState(() => paymentMethod = 'pay_at_store'),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: notesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Order Notes (Optional)',
                          hintText: 'Preferred delivery time or landmark',
                        ),
                      ),
                      if (submitError != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.errorRed.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            submitError!,
                            style: const TextStyle(color: AppColors.errorRed, fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: submitting
                            ? null
                            : () async {
                                if (!(formKey.currentState?.validate() ?? false)) return;
                                setSheetState(() {
                                  submitting = true;
                                  submitError = null;
                                });
                                try {
                                  final created = await appState.api.placeOrder(
                                    items: fromCart
                                        ? const []
                                        : lines
                                            .map((l) => {'product_id': l.productId, 'quantity': l.quantity})
                                            .toList(),
                                    fromCart: fromCart,
                                    fullName: nameCtrl.text.trim(),
                                    phone: phoneCtrl.text.trim(),
                                    deliveryAddress: addressCtrl.text.trim(),
                                    state: stateCtrl.text.trim(),
                                    district: districtCtrl.text.trim(),
                                    paymentMethod: paymentMethod,
                                    notes: notesCtrl.text.trim(),
                                  );
                                  if (fromCart) {
                                    await appState.refreshCart();
                                  }
                                  if (ctx.mounted) {
                                    setSheetState(() {
                                      placedOrder = created;
                                      submitting = false;
                                    });
                                  }
                                } catch (e) {
                                  if (ctx.mounted) {
                                    setSheetState(() {
                                      submitting = false;
                                      submitError = e.toString();
                                    });
                                  }
                                }
                              },
                        icon: submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.shopping_bag_rounded, size: 19),
                        label: Text(submitting ? 'Placing Order...' : 'Place Order • ₹${total.toStringAsFixed(0)}'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _PaymentOptionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.lightGreen : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primaryGreen : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: selected ? AppColors.darkGreen : AppColors.secondaryText, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.darkGreen : AppColors.primaryText,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: selected ? AppColors.primaryGreen : AppColors.secondaryText,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class OrdersHistorySheet {
  static Future<void> show(BuildContext context, AppState appState) async {
    List<AgriOrder> orders = [];
    bool loading = true;
    String? error;
    bool initialized = false;

    Future<void> load(StateSetter setSheetState, bool Function() isMounted) async {
      setSheetState(() {
        loading = true;
        error = null;
      });
      try {
        final data = await appState.api.listOrders();
        if (isMounted()) {
          setSheetState(() {
            orders = data;
            loading = false;
          });
        }
      } catch (e) {
        if (isMounted()) {
          setSheetState(() {
            error = e.toString();
            loading = false;
          });
        }
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!initialized) {
            initialized = true;
            Future.microtask(() => load(setSheetState, () => ctx.mounted));
          }
          return DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'My Agri Orders',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                      ),
                      IconButton(
                        onPressed: () => load(setSheetState, () => ctx.mounted),
                        icon: const Icon(Icons.refresh_rounded, color: AppColors.primaryGreen),
                        tooltip: 'Refresh orders',
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: loading
                        ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                        : error != null
                            ? Center(
                                child: Text(
                                  error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: AppColors.errorRed),
                                ),
                              )
                            : orders.isEmpty
                                ? const Center(
                                    child: Text(
                                      'You have not placed any orders yet.',
                                      style: TextStyle(color: AppColors.secondaryText),
                                    ),
                                  )
                                : ListView.separated(
                                    controller: scrollCtrl,
                                    itemCount: orders.length,
                                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                                    itemBuilder: (_, idx) {
                                      final order = orders[idx];
                                      final isCancelled = order.status == 'cancelled';
                                      return Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: AppColors.secondaryBackground,
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(color: AppColors.border),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  order.orderCode,
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w800,
                                                    color: AppColors.primaryText,
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: isCancelled
                                                        ? AppColors.errorRed.withValues(alpha: 0.1)
                                                        : AppColors.lightGreen,
                                                    borderRadius: BorderRadius.circular(10),
                                                  ),
                                                  child: Text(
                                                    order.statusLabel,
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w700,
                                                      color: isCancelled ? AppColors.errorRed : AppColors.darkGreen,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            for (final item in order.items)
                                              Padding(
                                                padding: const EdgeInsets.only(bottom: 3),
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        '${item.productName} (${item.packSize}) × ${item.quantity}',
                                                        style: const TextStyle(fontSize: 13),
                                                      ),
                                                    ),
                                                    Text(
                                                      '₹${item.lineTotal.toStringAsFixed(0)}',
                                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            const Divider(height: 14),
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    '${order.paymentLabel} • ${order.deliveryAddress}',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  '₹${order.totalAmount.toStringAsFixed(0)}',
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                    color: AppColors.darkGreen,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (order.status == 'placed') ...[
                                              const SizedBox(height: 8),
                                              Align(
                                                alignment: Alignment.centerRight,
                                                child: TextButton(
                                                  onPressed: () async {
                                                    final messenger = ScaffoldMessenger.of(ctx);
                                                    try {
                                                      await appState.api.cancelOrder(order.id);
                                                      await load(setSheetState, () => ctx.mounted);
                                                    } catch (e) {
                                                      messenger.showSnackBar(
                                                        SnackBar(content: Text(e.toString())),
                                                      );
                                                    }
                                                  },
                                                  style: TextButton.styleFrom(
                                                    foregroundColor: AppColors.errorRed,
                                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                    minimumSize: Size.zero,
                                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                  ),
                                                  child: const Text('Cancel Order', style: TextStyle(fontSize: 12.5)),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
