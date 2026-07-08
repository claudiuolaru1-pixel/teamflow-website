import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/auth/register_org_screen.dart';
import '../../features/auth/register_employee_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/employer/employer_home_screen.dart';
import '../../features/contractor/contractor_home_screen.dart';
import '../../features/employee/employee_home_screen.dart';
import '../../features/location_manager/location_manager_home_screen.dart';

// ── Route paths ──────────────────────────────────────────────────────────────
class AppRoutes {
  static const welcome             = '/';
  static const registerOrg         = '/register-org';
  static const registerEmployee    = '/register-employee';
  static const login               = '/login';
  static const employerHome        = '/employer';
  static const contractorHome      = '/contractor';
  static const employeeHome        = '/employee';
  static const locationManagerHome = '/location-manager';
}

// ── Session ──────────────────────────────────────────────────────────────────
class SessionNotifier extends Notifier<Map<String, dynamic>?> {
  @override Map<String, dynamic>? build() => null;
  void set(Map<String, dynamic> s) => state = s;
  void clear() => state = null;
  String? get role    => state?['role'];
  String? get orgId   => state?['orgId'];
  String? get orgType => state?['orgType'];
  String? get name    => state?['name'];
}

final sessionProvider =
    NotifierProvider<SessionNotifier, Map<String, dynamic>?>(SessionNotifier.new);

// ── Router ───────────────────────────────────────────────────────────────────
final appRouterProvider = Provider<GoRouter>((ref) {
  final session = ref.watch(sessionProvider);

  String? homeForSession(Map<String, dynamic>? s) {
    if (s == null) return null;
    final role    = s['role'] as String?;
    final orgType = s['orgType'] as String?;
    if (role == 'location_manager') return AppRoutes.locationManagerHome;
    if (role == 'employee') return AppRoutes.employeeHome;
    if (orgType == 'employer') return AppRoutes.employerHome;
    return AppRoutes.contractorHome; // contractor or agency admin
  }

  return GoRouter(
    initialLocation: AppRoutes.welcome,
    redirect: (ctx, state) {
      final loggedIn  = FirebaseAuth.instance.currentUser != null && session != null;
      final loc       = state.matchedLocation;
      final isAuthRoute = [
        AppRoutes.welcome, AppRoutes.registerOrg,
        AppRoutes.registerEmployee, AppRoutes.login,
      ].contains(loc);

      if (!loggedIn && !isAuthRoute) return AppRoutes.welcome;
      if (loggedIn && isAuthRoute)   return homeForSession(session);
      return null;
    },
    routes: [
      GoRoute(path: AppRoutes.welcome,          builder: (_, __) => const WelcomeScreen()),
      GoRoute(path: AppRoutes.registerOrg,       builder: (_, __) => const RegisterOrgScreen()),
      GoRoute(path: AppRoutes.registerEmployee,  builder: (_, __) => const RegisterEmployeeScreen()),
      GoRoute(path: AppRoutes.login,             builder: (_, __) => const LoginScreen()),
      GoRoute(path: AppRoutes.employerHome,      builder: (_, __) => const EmployerHomeScreen()),
      GoRoute(path: AppRoutes.contractorHome,    builder: (_, __) => const ContractorHomeScreen()),
      GoRoute(path: AppRoutes.employeeHome,      builder: (_, __) => const EmployeeHomeScreen()),
      GoRoute(path: AppRoutes.locationManagerHome, builder: (_, __) => const LocationManagerHomeScreen()),
    ],
  );
});
