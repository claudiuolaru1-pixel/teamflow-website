import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/router/app_router.dart';
import 'hours_entry_screen.dart';

class EmployeeHomeScreen extends ConsumerWidget {
  const EmployeeHomeScreen({super.key});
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
          Text('Hello, $name', style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 28),
          _tile(context, 'Log Today\'s Hours', 'Check in / check out',
            Icons.access_time_rounded, const Color(0xFF1B3A5C), () =>
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => const HoursEntryScreen()))),
          _tile(context, 'My Hours', 'View and download monthly timesheet',
            Icons.calendar_view_month_rounded, const Color(0xFF0277BD), () {}),
          _tile(context, 'My Schedule', 'See upcoming shifts',
            Icons.event_rounded, const Color(0xFF2E7D32), () {}),
        ]),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const HoursEntryScreen())),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Log Hours')),
    );
  }

  Widget _tile(BuildContext ctx, String title, String sub,
      IconData icon, Color color, VoidCallback onTap) =>
    Padding(padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: color,
            borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Icon(icon, color: Colors.white, size: 28),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white,
                  fontWeight: FontWeight.w700, fontSize: 16)),
                Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ])),
            const Icon(Icons.arrow_forward_ios_rounded,
              size: 14, color: Colors.white60),
          ]),
        ),
      ));
}
