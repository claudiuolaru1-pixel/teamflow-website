import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:teamflow/l10n/generated/app_localizations.dart';
import '../../core/router/app_router.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(flex: 2),
              Container(
                width: 56, height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFF1B3A5C),
                  borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.groups_rounded, color: Colors.white, size: 30),
              ),
              const SizedBox(height: 28),
              Text('TeamFlow',
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800, color: const Color(0xFF1B3A5C))),
              const SizedBox(height: 10),
              Text(l.tagline,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: const Color(0xFF6B7A8D), height: 1.5)),
              const Spacer(flex: 3),
              ElevatedButton.icon(
                onPressed: () => context.go(AppRoutes.registerOrg),
                icon: const Icon(Icons.business_rounded),
                label: Text(l.registerAsCompany),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => context.go(AppRoutes.registerEmployee),
                icon: const Icon(Icons.person_add_rounded),
                label: Text(l.registerAsEmployee),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF5831F)),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => context.go(AppRoutes.login),
                child: Text(l.alreadyHaveAccount),
              ),
              const SizedBox(height: 32),
              Center(child: Text('Free for up to 4 employees',
                style: TextStyle(color: Colors.grey[500], fontSize: 12))),
            ],
          ),
        ),
      ),
    );
  }
}
