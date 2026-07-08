import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:teamflow/l10n/generated/app_localizations.dart';
import '../../core/constants/app_constants.dart';

class EmployeeListScreen extends StatefulWidget {
  const EmployeeListScreen({super.key});
  @override State<EmployeeListScreen> createState() => _EmployeeListState();
}

class _EmployeeListState extends State<EmployeeListScreen> {
  List<Map<String, dynamic>> _employees = [];
  bool _loading = true;

  FirebaseFunctions get _fn =>
      FirebaseFunctions.instanceFor(region: AppConstants.functionsRegion);

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res  = await _fn.httpsCallable('getOrgUsers').call({});
      final data = res.data as Map<String, dynamic>;
      setState(() {
        _employees = List<Map<String, dynamic>>.from(data['users'] ?? []);
        _loading   = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
    }
  }

  Future<void> _delete(Map<String, dynamic> emp) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove Employee'),
        content: Text('Remove ${emp['name']} from your organisation?\n\n'
          'Their historical data will be preserved but their account will be deactivated.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel)),
          TextButton(onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remove')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _fn.httpsCallable('deleteEmployee').call({'userId': emp['userId']});
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${emp['name']} has been removed.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Employees'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _employees.isEmpty
              ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.people_outline_rounded,
                      size: 64, color: Colors.grey[300]),
                    const SizedBox(height: 16),
                    const Text('No employees yet',
                      style: TextStyle(color: Colors.grey)),
                  ]))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _employees.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final emp  = _employees[i];
                      final role = emp['role'] as String? ?? 'employee';
                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04),
                            blurRadius: 8, offset: const Offset(0, 2))],
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                          leading: CircleAvatar(
                            backgroundColor: _roleColor(role).withOpacity(0.15),
                            child: Text(_initials(emp['name'] ?? ''),
                              style: TextStyle(color: _roleColor(role),
                                fontWeight: FontWeight.w700))),
                          title: Text(emp['name'] ?? '',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 2),
                              Text(emp['email'] ?? '',
                                style: const TextStyle(fontSize: 12)),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _roleColor(role).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20)),
                                child: Text(_roleLabel(role),
                                  style: TextStyle(fontSize: 11,
                                    color: _roleColor(role),
                                    fontWeight: FontWeight.w600))),
                            ]),
                          trailing: role != 'admin'
                              ? IconButton(
                                  icon: const Icon(Icons.person_remove_rounded,
                                    color: Colors.red, size: 20),
                                  onPressed: () => _delete(emp))
                              : null,
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  String _roleLabel(String role) {
    const map = {
      'admin': 'Admin', 'hr_planning': 'HR / Planning',
      'location_manager': 'Location Manager', 'employee': 'Employee',
    };
    return map[role] ?? role;
  }

  Color _roleColor(String role) {
    const map = {
      'admin': Color(0xFF1B3A5C), 'hr_planning': Color(0xFF0277BD),
      'location_manager': Color(0xFF2E7D32), 'employee': Color(0xFF6B7A8D),
    };
    return map[role] ?? Colors.grey;
  }
}
