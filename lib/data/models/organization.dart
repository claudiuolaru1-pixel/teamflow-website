import 'package:cloud_firestore/cloud_firestore.dart';
class Organization {
  final String orgId, type, name, adminUserId, plan, companyCode, employeeCode, currency, timezone;
  final DateTime createdAt;
  const Organization({required this.orgId, required this.type, required this.name,
    required this.adminUserId, required this.plan, required this.companyCode,
    required this.employeeCode, required this.currency, required this.timezone,
    required this.createdAt});
  factory Organization.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return Organization(orgId: doc.id, type: d['type'] ?? 'employer', name: d['name'] ?? '',
      adminUserId: d['adminUserId'] ?? '', plan: d['plan'] ?? 'free',
      companyCode: d['companyCode'] ?? '', employeeCode: d['employeeCode'] ?? '',
      currency: d['currency'] ?? 'EUR', timezone: d['timezone'] ?? 'Europe/Brussels',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now());
  }
}
