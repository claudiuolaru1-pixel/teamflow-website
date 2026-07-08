import 'package:cloud_firestore/cloud_firestore.dart';
class OrgLink {
  final String linkId, employerId, linkedOrgId, linkedOrgType, status;
  final DateTime createdAt;
  const OrgLink({required this.linkId, required this.employerId, required this.linkedOrgId,
    required this.linkedOrgType, required this.status, required this.createdAt});
  factory OrgLink.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return OrgLink(linkId: doc.id, employerId: d['employerId'] ?? '',
      linkedOrgId: d['linkedOrgId'] ?? '', linkedOrgType: d['linkedOrgType'] ?? '',
      status: d['status'] ?? 'active',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now());
  }
}
