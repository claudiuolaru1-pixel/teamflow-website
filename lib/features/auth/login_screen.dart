import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:teamflow/l10n/generated/app_localizations.dart';
import '../../core/constants/app_constants.dart';
import '../../core/router/app_router.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _pinCtrl   = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() { _loading = true; _error = null; });
    try {
      final credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
            email: _emailCtrl.text.trim(),
            password: _pinCtrl.text);

      // Ensure custom claims are present
      await credential.user!.getIdToken(true);
      var tokenResult = await credential.user!.getIdTokenResult();
      var claims = tokenResult.claims ?? {};

      // If claims missing, call refreshClaims
      if (claims['orgId'] == null) {
        final fn = FirebaseFunctions.instanceFor(region: AppConstants.functionsRegion);
        final res = await fn.httpsCallable('refreshClaims').call({});
        final data = res.data as Map<String, dynamic>;
        claims = data;
        await credential.user!.getIdToken(true);
      }

      ref.read(sessionProvider.notifier).set({
        'orgId':   claims['orgId'],
        'orgType': claims['orgType'],
        'role':    claims['role'],
        'name':    claims['name'],
      });

      if (!mounted) return;
      _navigateToHome(claims['role'] as String?, claims['orgType'] as String?);
    } on FirebaseAuthException catch (e) {
      setState(() => _error = AppLocalizations.of(context).wrongEmailOrPin);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  void _navigateToHome(String? role, String? orgType) {
    if (role == 'location_manager') { context.go(AppRoutes.locationManagerHome); return; }
    if (role == 'employee')         { context.go(AppRoutes.employeeHome);        return; }
    if (orgType == 'employer')      { context.go(AppRoutes.employerHome);        return; }
    context.go(AppRoutes.contractorHome);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.signIn),
        leading: BackButton(onPressed: () => context.go(AppRoutes.welcome)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              _label(l.yourEmail),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'your@email.com',
                  prefixIcon: const Icon(Icons.email_rounded)),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 20),
              _label(l.pin),
              TextField(
                controller: _pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: AppConstants.pinLength,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  hintText: '••••••',
                  prefixIcon: const Icon(Icons.lock_rounded),
                  counterText: ''),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) { if (_canSignIn) _signIn(); },
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red)),
                  child: Row(children: [
                    const Icon(Icons.error_outline_rounded, color: Colors.red, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_error!,
                      style: const TextStyle(color: Colors.red, fontSize: 13))),
                  ]),
                ),
              ],
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _canSignIn ? _signIn : null,
                child: _loading
                    ? const SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l.signIn),
              ),
              const SizedBox(height: 16),
              Center(child: Text(l.forgotPin,
                style: TextStyle(color: Colors.grey[500], fontSize: 13))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)));

  bool get _canSignIn =>
      _emailCtrl.text.contains('@') &&
      _pinCtrl.text.length == AppConstants.pinLength && !_loading;

  @override
  void dispose() { _emailCtrl.dispose(); _pinCtrl.dispose(); super.dispose(); }
}
