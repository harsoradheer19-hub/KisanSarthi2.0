class UserProfile {
  final String id;
  final String fullName;
  final String phone;
  final String email;
  final String state;
  final String district;
  final String village;
  final String preferredLanguage;
  final bool notificationsEnabled;

  const UserProfile({
    required this.id,
    required this.fullName,
    required this.phone,
    this.email = '',
    this.state = '',
    this.district = '',
    this.village = '',
    this.preferredLanguage = 'English',
    this.notificationsEnabled = true,
  });

  String get firstName {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'Farmer';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String get displayLocation {
    final parts = [district, state].where((e) => e.trim().isNotEmpty).toList();
    if (parts.isEmpty) return village.isNotEmpty ? village : 'India';
    return parts.join(', ');
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? 'Farmer').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      state: (json['state'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      village: (json['village'] ?? '').toString(),
      preferredLanguage: (json['preferred_language'] ?? 'English').toString(),
      notificationsEnabled: json['notifications_enabled'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'full_name': fullName,
        'phone': phone,
        'email': email,
        'state': state,
        'district': district,
        'village': village,
        'preferred_language': preferredLanguage,
        'notifications_enabled': notificationsEnabled,
      };
}
