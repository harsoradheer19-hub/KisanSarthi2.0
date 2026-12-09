class ImageAnalysisResult {
  final String? id;
  final String cropName;
  final String imageUrl;
  final List<String> observations;
  final List<String> possibleSymptoms;
  final List<String> recommendedNextSteps;
  final String uncertaintyNotice;
  final String whenToContactExpert;
  final String modelUsed;

  const ImageAnalysisResult({
    this.id,
    required this.cropName,
    this.imageUrl = '',
    required this.observations,
    required this.possibleSymptoms,
    required this.recommendedNextSteps,
    required this.uncertaintyNotice,
    required this.whenToContactExpert,
    required this.modelUsed,
  });

  factory ImageAnalysisResult.fromJson(Map<String, dynamic> json) {
    return ImageAnalysisResult(
      id: json['id']?.toString(),
      cropName: (json['crop_name'] ?? '').toString(),
      imageUrl: (json['image_url'] ?? '').toString(),
      observations: List<String>.from((json['observations'] as List?) ?? []),
      possibleSymptoms: List<String>.from((json['possible_symptoms'] as List?) ?? []),
      recommendedNextSteps: List<String>.from((json['recommended_next_steps'] as List?) ?? []),
      uncertaintyNotice: (json['uncertainty_notice'] ?? '').toString(),
      whenToContactExpert: (json['when_to_contact_expert'] ?? '').toString(),
      modelUsed: (json['model_used'] ?? '').toString(),
    );
  }
}
