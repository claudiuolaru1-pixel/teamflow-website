import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:teamflow/l10n/generated/app_localizations.dart';
import '../../core/constants/app_constants.dart';
import '../../core/router/app_router.dart';

class RegisterEmployeeScreen extends ConsumerStatefulWidget {
  const RegisterEmployeeScreen({super.key});
  @override ConsumerState<RegisterEmployeeScreen> createState() => _RegEmpState();
}

class _RegEmpState extends ConsumerState<RegisterEmployeeScreen> {
  int _step = 0;
  final _codeCtrl    = TextEditingController();
  final _nameCtrl    = TextEditingController();
  final _emailCtrl   = TextEditingController();
  final _pinCtrl     = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _loading = false;
  String? _orgId, _orgName, _error;

  Future<void> _validateCode() async {
    setState(() { _loading = true; _error = null; });
    try {
      final fn = FirebaseFunctions.instanceFor(region: AppConstants.functionsRegion);
      final res = await fn.httpsCallable('validateEmployeeCode').call({
        'code': _codeCtrl.text.trim().toUpperCase(),
      });
      final data = res.data as Map<String, dynamic>;
      setState(() {
        _orgId   = data['orgId']   as String;
        _orgName = data['orgName'] as String;
        _step = 1;
      });
    } catch (e) {
      setState(() => _error = AppLocalizations.of(context).orgNotFound);
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _register() async {
    setState(() { _loading = true; _error = null; });
    try {
      // Create Firebase Auth user
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailCtrl.text.trim(),
            password: _pinCtrl.text);

      // Complete registration in Firestore + set claims
      final fn = FirebaseFunctions.instanceFor(region: AppConstants.functionsRegion);
      final result = await fn.httpsCallable('completeEmployeeRegistration').call({
        'name':  _nameCtrl.text.trim(),
        'orgId': _orgId,
      });

      // Refresh token for claims
      await credential.user!.getIdToken(true);
      final tokenResult = await credential.user!.getIdTokenResult();
      final claims = tokenResult.claims ?? {};

      ref.read(sessionProvider.notifier).set({
        'orgId':   claims['orgId']   ?? _orgId,
        'orgType': claims['orgType'] ?? '',
        'role':    claims['role']    ?? 'employee',
        'name':    claims['name']    ?? _nameCtrl.text.trim(),
      });

      if (!mounted) return;
      context.go(AppRoutes.employeeHome);
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? e.code);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.registerEmployeeTitle),
        leading: BackButton(onPressed: () {
          if (_step == 0) context.go(AppRoutes.welcome);
          else setState(() { _step--; _error = null; });
        }),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _step == 0 ? _step0(l) : _step1(l),
        ),
      ),
    );
  }

  Widget _step0(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 8),
      Text(l.enterOrgCodeLabel,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      const SizedBox(height: 10),
      TextField(
        controller: _codeCtrl,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          hintText: l.orgCodeHint,
          prefixIcon: const Icon(Icons.qr_code_rounded)),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _validateCode(),
      ),
      if (_error != null) ...[
        const SizedBox(height: 10),
        Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
      ],
      const SizedBox(height: 8),
      Text(l.orgCodeExplainer,
        style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      const SizedBox(height: 32),
      ElevatedButton(
        onPressed: _codeCtrl.text.length >= 6 && !_loading ? _validateCode : null,
        child: _loading
            ? const SizedBox(width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(l.findOrg),
      ),
    ],
  );

  Widget _step1(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.green[50],
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.green)),
        child: Row(children: [
          const Icon(Icons.check_circle_rounded, color: Colors.green, size: 20),
          const SizedBox(width: 8),
          Text('${l.orgFound}: $_orgName',
            style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.green)),
        ]),
      ),
      const SizedBox(height: 24),
      _label(l.yourFullName),
      _field(_nameCtrl, l.yourFullName),
      const SizedBox(height: 16),
      _label(l.yourEmail),
      _field(_emailCtrl, 'your@email.com',
        keyboardType: TextInputType.emailAddress),
      const SizedBox(height: 16),
      _label(l.choosePin),
      _pinField(_pinCtrl, l.sixDigitPin),
      const SizedBox(height: 16),
      _label(l.confirmPin),
      _pinField(_confirmCtrl, l.sixDigitPin),
      if (_pinCtrl.text.isNotEmpty && _confirmCtrl.text.isNotEmpty &&
          _pinCtrl.text != _confirmCtrl.text)
        Padding(padding: const EdgeInsets.only(top: 8),
          child: Text(l.pinsDoNotMatch,
            style: const TextStyle(color: Colors.red))),
      if (_error != null) ...[
        const SizedBox(height: 10),
        Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
      ],
      const SizedBox(height: 32),
      ElevatedButton(
        onPressed: _canRegister ? _register : null,
        child: _loading
            ? const SizedBox(width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(l.register),
      ),
    ],
  );

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)));

  Widget _field(TextEditingController ctrl, String hint,
      {TextInputType? keyboardType}) => TextField(
    controller: ctrl, keyboardType: keyboardType,
    decoration: InputDecoration(hintText: hint),
    onChanged: (_) => setState(() {}));

  Widget _pinField(TextEditingController ctrl, String hint) => TextField(
    controller: ctrl, obscureText: true,
    keyboardType: TextInputType.number, maxLength: AppConstants.pinLength,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(hintText: hint, counterText: ''),
    onChanged: (_) => setState(() {}));

  bool get _canRegister =>
      _nameCtrl.text.isNotEmpty && _emailCtrl.text.contains('@') &&
      _pinCtrl.text.length == AppConstants.pinLength &&
      _pinCtrl.text == _confirmCtrl.text && !_loading;

  @override
  void dispose() {
    _codeCtrl.dispose(); _nameCtrl.dispose();
    _emailCtrl.dispose(); _pinCtrl.dispose(); _confirmCtrl.dispose();
    super.dispose();
  }
}
