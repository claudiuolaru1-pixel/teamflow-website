import 'package:cloud_firestore/cloud_firestore.dart';
class HoursEntry {
  final String entryId, userId, orgId, date, type, location, status;
  final double hoursWorked, overtimeHours;
  final DateTime createdAt;
  final String? notes, approvedBy;
  final DateTime? approvedAt;
  bool get isOvertime => overtimeHours > 0;
  const HoursEntry({required this.entryId, required this.userId, required this.orgId,
    required this.date, required this.type, required this.location, required this.status,
    required this.hoursWorked, required this.overtimeHours, required this.createdAt,
    this.notes, this.approvedBy, this.approvedAt});
  factory HoursEntry.fromMap(String id, Map<String, dynamic> d) => HoursEntry(
    entryId: id, userId: d['userId'] ?? '', orgId: d['orgId'] ?? '',
    date: d['date'] ?? '', type: d['type'] ?? 'work', location: d['location'] ?? '',
    status: d['status'] ?? 'pending',
    hoursWorked: (d['hoursWorked'] ?? 0).toDouble(),
    overtimeHours: (d['overtimeHours'] ?? 0).toDouble(),
    createdAt: d['createdAt'] != null
        ? DateTime.tryParse(d['createdAt'] as String) ?? DateTime.now() : DateTime.now(),
    notes: d['notes'], approvedBy: d['approvedBy'],
    approvedAt: d['approvedAt'] != null
        ? DateTime.tryParse(d['approvedAt'] as String) : null);
}
