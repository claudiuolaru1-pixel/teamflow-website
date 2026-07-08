import 'package:cloud_firestore/cloud_firestore.dart';
class AppUser {
  final String userId, orgId, orgType, role, name, email;
  final bool active;
  final DateTime createdAt;
  final List<String> locationIds;
  final String? fcmToken;
  const AppUser({required this.userId, required this.orgId, required this.orgType,
    required this.role, required this.name, required this.email, required this.active,
    required this.createdAt, required this.locationIds, this.fcmToken});
  factory AppUser.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return AppUser(userId: doc.id, orgId: d['orgId'] ?? '', orgType: d['orgType'] ?? '',
      role: d['role'] ?? 'employee', name: d['name'] ?? '', email: d['email'] ?? '',
      active: d['active'] ?? true,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      locationIds: List<String>.from(d['locationIds'] ?? []),
      fcmToken: d['fcmToken']);
  }
}
