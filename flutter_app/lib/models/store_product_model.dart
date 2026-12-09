class StoreProduct {
  final String id;
  final String slug;
  final String name;
  final String category;
  final String brand;
  final String sellerName;
  final String manufacturer;
  final String packSize;
  final double priceInr;
  final List<String> targetCrops;
  final List<String> problemTags;
  final String recommendationReason;
  final String description;
  final String usageInstructions;
  final String precautions;
  final String imageKey;
  final bool inStock;

  const StoreProduct({
    required this.id,
    required this.slug,
    required this.name,
    required this.category,
    required this.brand,
    required this.sellerName,
    required this.manufacturer,
    required this.packSize,
    required this.priceInr,
    required this.targetCrops,
    required this.problemTags,
    required this.recommendationReason,
    required this.description,
    required this.usageInstructions,
    required this.precautions,
    required this.imageKey,
    this.inStock = true,
  });

  factory StoreProduct.fromJson(Map<String, dynamic> json) {
    return StoreProduct(
      id: (json['id'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      brand: (json['brand'] ?? '').toString(),
      sellerName: (json['seller_name'] ?? '').toString(),
      manufacturer: (json['manufacturer'] ?? '').toString(),
      packSize: (json['pack_size'] ?? '').toString(),
      priceInr: (json['price_inr'] as num?)?.toDouble() ?? 0,
      targetCrops: List<String>.from((json['target_crops'] as List?) ?? []),
      problemTags: List<String>.from((json['problem_tags'] as List?) ?? []),
      recommendationReason: (json['recommendation_reason'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      usageInstructions: (json['usage_instructions'] ?? '').toString(),
      precautions: (json['precautions'] ?? '').toString(),
      imageKey: (json['image_key'] ?? 'generic').toString(),
      inStock: json['in_stock'] != false,
    );
  }
}

class CartItem {
  final String id;
  final String productId;
  final int quantity;
  final StoreProduct? product;

  const CartItem({
    required this.id,
    required this.productId,
    required this.quantity,
    this.product,
  });

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: (json['id'] ?? '').toString(),
      productId: (json['product_id'] ?? '').toString(),
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      product: json['agri_products'] is Map<String, dynamic>
          ? StoreProduct.fromJson(json['agri_products'] as Map<String, dynamic>)
          : (json['product'] is Map<String, dynamic>
              ? StoreProduct.fromJson(json['product'] as Map<String, dynamic>)
              : null),
    );
  }
}

class AgriOrderItem {
  final String id;
  final String productId;
  final String productName;
  final String packSize;
  final String sellerName;
  final double unitPrice;
  final int quantity;
  final double lineTotal;

  const AgriOrderItem({
    required this.id,
    required this.productId,
    required this.productName,
    this.packSize = '',
    this.sellerName = '',
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
  });

  factory AgriOrderItem.fromJson(Map<String, dynamic> json) {
    return AgriOrderItem(
      id: (json['id'] ?? '').toString(),
      productId: (json['product_id'] ?? '').toString(),
      productName: (json['product_name'] ?? '').toString(),
      packSize: (json['pack_size'] ?? '').toString(),
      sellerName: (json['seller_name'] ?? '').toString(),
      unitPrice: (json['unit_price'] as num?)?.toDouble() ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      lineTotal: (json['line_total'] as num?)?.toDouble() ?? 0,
    );
  }
}

class AgriOrder {
  final String id;
  final String orderCode;
  final String fullName;
  final String phone;
  final String deliveryAddress;
  final String state;
  final String district;
  final String paymentMethod;
  final String notes;
  final double totalAmount;
  final String status;
  final DateTime? createdAt;
  final List<AgriOrderItem> items;

  const AgriOrder({
    required this.id,
    required this.orderCode,
    required this.fullName,
    required this.phone,
    required this.deliveryAddress,
    this.state = '',
    this.district = '',
    required this.paymentMethod,
    this.notes = '',
    required this.totalAmount,
    required this.status,
    this.createdAt,
    this.items = const [],
  });

  String get paymentLabel =>
      paymentMethod == 'pay_at_store' ? 'Pay at Seller Store' : 'Cash on Delivery';

  String get statusLabel {
    switch (status.toLowerCase()) {
      case 'placed':
        return 'Order Placed';
      case 'confirmed':
        return 'Confirmed';
      case 'dispatched':
        return 'Dispatched';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }

  factory AgriOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? [];
    return AgriOrder(
      id: (json['id'] ?? '').toString(),
      orderCode: (json['order_code'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      deliveryAddress: (json['delivery_address'] ?? '').toString(),
      state: (json['state'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      paymentMethod: (json['payment_method'] ?? 'cash_on_delivery').toString(),
      notes: (json['notes'] ?? '').toString(),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      status: (json['status'] ?? 'placed').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(AgriOrderItem.fromJson)
          .toList(),
    );
  }
}
