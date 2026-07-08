import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/router/app_router.dart';
import 'employee_list_screen.dart';
import 'invite_employee_screen.dart';
import '../shared/payment_history_screen.dart';

class EmployerHomeScreen extends ConsumerWidget {
  const EmployerHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final name    = session?['name'] ?? '';
    return Scaffold(
      appBar: AppBar(
        title: const Text('TeamFlow'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              ref.read(sessionProvider.notifier).clear();
              if (context.mounted) context.go(AppRoutes.welcome);
            }),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Welcome, $name', style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('Employer Dashboard', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 28),
          _tile(context, 'Employees', 'View and manage your team',
            Icons.people_rounded, () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const EmployeeListScreen()))),
          _tile(context, 'Invite Employee', 'Generate a personal invitation code',
            Icons.person_add_rounded, () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const InviteEmployeeScreen()))),
          _tile(context, 'Payment History', 'View payments and send invoices',
            Icons.receipt_long_rounded, () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const PaymentHistoryScreen()))),
          _tile(context, 'Schedule', 'Upload and distribute work schedules',
            Icons.calendar_month_rounded, () {}),
          _tile(context, 'Reports', 'Download monthly timesheets',
            Icons.bar_chart_rounded, () {}),
          _tile(context, 'Linked Organisations', 'Manage contractors and agencies',
            Icons.link_rounded, () {}),
          _tile(context, 'Settings', 'Codes, plan, and account',
            Icons.settings_rounded, () {}),
        ]),
      ),
    );
  }

  Widget _tile(BuildContext ctx, String title, String sub, IconData icon, VoidCallback onTap) =>
    Padding(padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04),
              blurRadius: 8, offset: const Offset(0, 2))]),
          child: Row(children: [
            Container(width: 44, height: 44,
              decoration: BoxDecoration(color: const Color(0xFFEAF0F8),
                borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: const Color(0xFF1B3A5C), size: 20)),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(sub, style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ])),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
          ]),
        ),
      ));
}
