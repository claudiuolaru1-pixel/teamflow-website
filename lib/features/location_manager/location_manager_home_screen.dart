import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/router/app_router.dart';

class LocationManagerHomeScreen extends ConsumerWidget {
  const LocationManagerHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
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
            },
          ),
        ],
      ),
      body: Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('LocationManager Dashboard',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('Welcome, ${session?['name'] ?? ''}',
            style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 32),
          const Text('Phase 2 features coming soon',
            style: TextStyle(color: Colors.grey, fontSize: 13)),
        ]),
      ),
    );
  }
}
