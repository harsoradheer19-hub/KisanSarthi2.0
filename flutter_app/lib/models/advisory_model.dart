class RecommendedProduct {
  final String id;
  final String name;
  final String category;
  final String brand;
  final String sellerName;
  final String manufacturer;
  final String packSize;
  final double priceInr;
  final String recommendationReason;
  final String usageInstructions;
  final String precautions;
  final String imageKey;

  const RecommendedProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.brand,
    required this.sellerName,
    required this.manufacturer,
    required this.packSize,
    required this.priceInr,
    required this.recommendationReason,
    required this.usageInstructions,
    required this.precautions,
    required this.imageKey,
  });

  factory RecommendedProduct.fromJson(Map<String, dynamic> json) {
    return RecommendedProduct(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      brand: (json['brand'] ?? '').toString(),
      sellerName: (json['seller_name'] ?? '').toString(),
      manufacturer: (json['manufacturer'] ?? '').toString(),
      packSize: (json['pack_size'] ?? '').toString(),
      priceInr: (json['price_inr'] as num?)?.toDouble() ?? 0,
      recommendationReason: (json['recommendation_reason'] ?? '').toString(),
      usageInstructions: (json['usage_instructions'] ?? '').toString(),
      precautions: (json['precautions'] ?? '').toString(),
      imageKey: (json['image_key'] ?? 'generic').toString(),
    );
  }
}

class AdvisoryResult {
  final String? id;
  final String crop;
  final String problem;
  final String duration;
  final List<String> possibleCauses;
  final List<String> recommendedActions;
  final String precautions;
  final String whenToContactExpert;
  final String disclaimer;
  final List<String> sourceReferences;
  final List<RecommendedProduct> recommendedProducts;
  final String modelUsed;

  const AdvisoryResult({
    this.id,
    required this.crop,
    required this.problem,
    required this.duration,
    required this.possibleCauses,
    required this.recommendedActions,
    required this.precautions,
    required this.whenToContactExpert,
    required this.disclaimer,
    required this.sourceReferences,
    required this.recommendedProducts,
    required this.modelUsed,
  });

  factory AdvisoryResult.fromJson(Map<String, dynamic> json) {
    return AdvisoryResult(
      id: json['id']?.toString(),
      crop: (json['crop'] ?? '').toString(),
      problem: (json['problem'] ?? '').toString(),
      duration: (json['duration'] ?? '').toString(),
      possibleCauses: List<String>.from((json['possible_causes'] as List?) ?? []),
      recommendedActions: List<String>.from((json['recommended_actions'] as List?) ?? []),
      precautions: (json['precautions'] ?? '').toString(),
      whenToContactExpert: (json['when_to_contact_expert'] ?? '').toString(),
      disclaimer: (json['disclaimer'] ?? '').toString(),
      sourceReferences: List<String>.from((json['source_references'] as List?) ?? []),
      recommendedProducts: ((json['recommended_products'] as List?) ?? [])
          .map((e) => RecommendedProduct.fromJson(e as Map<String, dynamic>))
          .toList(),
      modelUsed: (json['model_used'] ?? '').toString(),
    );
  }
}
