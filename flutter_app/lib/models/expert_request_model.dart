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
  final String assignedExpertName;
  final String createdAt;
  final String updatedAt;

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
    this.assignedExpertName = '',
    this.createdAt = '',
    this.updatedAt = '',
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
      assignedExpertName: (json['assigned_expert_name'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  /// Current progress stage (0..3) for farmer status tracking.
  int get stepIndex {
    final s = status.toLowerCase();
    if (s.contains('responded') || s.contains('resolved') || s.contains('closed') || s.contains('rejected')) {
      return 3;
    }
    if (s.contains('review') && !s.contains('pending')) return 2;
    if (s.contains('assigned')) return 1;
    return 0;
  }

  /// Plain-language explanation of what is currently happening with the request.
  String get statusDetail {
    final expertLabel = assignedExpertName.isNotEmpty ? assignedExpertName : 'an agricultural expert';
    final s = status.toLowerCase();
    if (s.contains('responded') || s.contains('resolved')) {
      return '$expertLabel has reviewed your issue and shared guidance below.';
    }
    if (s.contains('closed') || s.contains('rejected')) {
      return 'This request has been closed.';
    }
    if (s.contains('review') && !s.contains('pending')) {
      return '$expertLabel is actively reviewing your crop symptoms and details.';
    }
    if (s.contains('assigned')) {
      return 'Assigned to $expertLabel. They are reviewing your problem details.';
    }
    return 'Request received and waiting in queue to be assigned to an agricultural expert.';
  }
}
