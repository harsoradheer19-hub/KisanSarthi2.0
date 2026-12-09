class ExpertRequestModel {
  final String id;
  final String requestCode;
  final String fullName;
  final String phone;
  final String email;
  final String state;
  final String district;
  final String village;
  final String cropName;
  final String problemCategory;
  final String description;
  final List<String> imageUrls;
  final String status;
  final String expertNotes;
  final String createdAt;

  const ExpertRequestModel({
    required this.id,
    required this.requestCode,
    required this.fullName,
    required this.phone,
    this.email = '',
    this.state = '',
    this.district = '',
    this.village = '',
    required this.cropName,
    required this.problemCategory,
    required this.description,
    this.imageUrls = const [],
    required this.status,
    this.expertNotes = '',
    this.createdAt = '',
  });

  factory ExpertRequestModel.fromJson(Map<String, dynamic> json) {
    return ExpertRequestModel(
      id: (json['id'] ?? '').toString(),
      requestCode: (json['request_code'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      state: (json['state'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      village: (json['village'] ?? '').toString(),
      cropName: (json['crop_name'] ?? '').toString(),
      problemCategory: (json['problem_category'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      imageUrls: List<String>.from((json['image_urls'] as List?) ?? []),
      status: (json['status'] ?? 'Pending Review').toString(),
      expertNotes: (json['expert_notes'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}
