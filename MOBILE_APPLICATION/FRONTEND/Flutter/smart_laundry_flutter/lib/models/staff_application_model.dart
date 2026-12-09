class StaffApplicationModel {
  final String userId;
  final String email;
  final String name;
  final String? phone;
  final String? address;
  final String status;

  StaffApplicationModel({
    required this.userId,
    required this.email,
    required this.name,
    this.phone,
    this.address,
    required this.status,
  });

  factory StaffApplicationModel.fromJson(Map<String, dynamic> json) {
    return StaffApplicationModel(
      userId: json['userId'] ?? json['user_id'] ?? '',
      email: json['email'] ?? '',
      name: json['name'] ?? '',
      phone: json['phone'],
      address: json['address'],
      status: json['status'] ?? 'pending',
    );
  }
}
