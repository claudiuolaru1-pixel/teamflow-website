import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:go_router/go_router.dart';
import 'package:teamflow/l10n/generated/app_localizations.dart';
import '../../core/constants/app_constants.dart';
import '../../core/router/app_router.dart';

class RegisterOrgScreen extends ConsumerStatefulWidget {
  const RegisterOrgScreen({super.key});
  @override ConsumerState<RegisterOrgScreen> createState() => _RegisterOrgState();
}

class _RegisterOrgState extends ConsumerState<RegisterOrgScreen> {
  int _step = 0;

  // Step 0 — org type + details
  String _orgType = 'employer';
  final _orgNameCtrl   = TextEditingController();
  final _ownerCtrl     = TextEditingController();
  final _empCodeCtrl   = TextEditingController();

  // Step 1 — employee count
  int _employeeCount = 1;
  String get _detectedPlan => AppConstants.planForCount(_employeeCount);
  int    get _monthlyPrice => AppConstants.planPrices[_detectedPlan] ?? 19;

  // Step 2 — email + PIN
  final _emailCtrl   = TextEditingController();
  final _pinCtrl     = TextEditingController();
  final _confirmCtrl = TextEditingController();

  // Step 3 — card (Stripe)
  final _cardCtrl = CardFormEditController();
  String? _clientSecret;
  String? _trialEndsAt;

  // Step 4 — success
  String? _companyCode, _employeeCode;

  bool _loading = false;
  String? _error;

  FirebaseFunctions get _fn =>
      FirebaseFunctions.instanceFor(region: AppConstants.functionsRegion);

  // ── Step transitions ──────────────────────────────────────────────────

  Future<void> _onStep2Done() async {
    // Create Firebase Auth user, then get setup intent
    setState(() { _loading = true; _error = null; });
    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailCtrl.text.trim(), password: _pinCtrl.text);
      final res = await _fn.httpsCallable('createSetupIntent').call({
        'email':         _emailCtrl.text.trim(),
        'name':          _ownerCtrl.text.trim(),
        'employeeCount': _employeeCount,
      });
      final data = res.data as Map<String, dynamic>;
      setState(() {
        _clientSecret = data['clientSecret'] as String;
        _trialEndsAt  = data['trialEnds']    as String;
        _step = 3;
      });
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? e.code);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _onCardDone() async {
    setState(() { _loading = true; _error = null; });
    try {
      // Confirm SetupIntent with card details (€0 auth)
      await Stripe.instance.confirmSetupIntent(
        paymentIntentClientSecret: _clientSecret!,
        params: const PaymentMethodParams.card(
          paymentMethodData: PaymentMethodData(),
        ),
      );

      // Finalize: create org + subscription
      final res = await _fn.httpsCallable('finalizeRegistration').call({
        'orgType':      _orgType,
        'orgName':      _orgNameCtrl.text.trim(),
        'ownerName':    _ownerCtrl.text.trim(),
        'employerCode': _empCodeCtrl.text.trim().isEmpty ? null : _empCodeCtrl.text.trim(),
      });
      final data = res.data as Map<String, dynamic>;

      final user = FirebaseAuth.instance.currentUser!;
      await user.getIdToken(true);
      final tokenResult = await user.getIdTokenResult();
      final claims = tokenResult.claims ?? {};

      ref.read(sessionProvider.notifier).set({
        'orgId':   claims['orgId']   ?? data['orgId'],
        'orgType': claims['orgType'] ?? _orgType,
        'role':    claims['role']    ?? 'admin',
        'name':    claims['name']    ?? _ownerCtrl.text.trim(),
      });

      setState(() {
        _companyCode  = data['companyCode']  as String;
        _employeeCode = data['employeeCode'] as String;
        _step = 4;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  void _showError(String msg) => setState(() => _error = msg);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.registerOrgTitle),
        leading: _step < 4
            ? BackButton(onPressed: () {
                if (_step == 0) context.go(AppRoutes.welcome);
                else setState(() { _step--; _error = null; });
              })
            : null,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: [
            _step0(l), _step1(l), _step2(l), _step3(l), _step4(l),
          ][_step],
        ),
      ),
    );
  }

  // ── Step 0: Org type + details ────────────────────────────────────────
  Widget _step0(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(l.selectOrgType),
      _radio(l.orgTypeEmployer, 'employer', Icons.domain_rounded),
      _radio(l.orgTypeContractor, 'contractor', Icons.construction_rounded),
      _radio(l.orgTypeAgency, 'agency', Icons.people_rounded),
      const SizedBox(height: 20),
      _label(l.yourCompanyName),
      _field(_orgNameCtrl, l.yourCompanyName),
      const SizedBox(height: 14),
      _label(l.yourFullName),
      _field(_ownerCtrl, l.yourFullName),
      if (_orgType != 'employer') ...[
        const SizedBox(height: 20),
        _label(l.linkToEmployer),
        _field(_empCodeCtrl, l.employerCodeHint),
        Padding(padding: const EdgeInsets.only(top: 6),
          child: Text(l.linkToEmployerHint,
            style: TextStyle(color: Colors.grey[600], fontSize: 12))),
      ],
      const SizedBox(height: 32),
      ElevatedButton(
        onPressed: _orgNameCtrl.text.isNotEmpty && _ownerCtrl.text.isNotEmpty
            ? () => setState(() => _step = 1) : null,
        child: Text(l.next)),
    ],
  );

  // ── Step 1: Employee count → plan detection ───────────────────────────
  Widget _step1(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(l.howManyEmployees,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Text(l.employeeCountHint,
        style: TextStyle(color: Colors.grey[600], fontSize: 13)),
      const SizedBox(height: 24),
      Row(children: [
        IconButton(
          onPressed: _employeeCount > 1
              ? () => setState(() => _employeeCount--)
              : null,
          icon: const Icon(Icons.remove_circle_rounded),
          color: const Color(0xFF1B3A5C), iconSize: 32),
        Expanded(child: Center(child: Text('$_employeeCount',
          style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w800)))),
        IconButton(
          onPressed: () => setState(() => _employeeCount++),
          icon: const Icon(Icons.add_circle_rounded),
          color: const Color(0xFF1B3A5C), iconSize: 32),
      ]),
      const SizedBox(height: 8),
      Center(child: Text(l.employeesLabel,
        style: TextStyle(color: Colors.grey[500], fontSize: 13))),
      const SizedBox(height: 28),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF1B3A5C),
          borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_planLabel(_detectedPlan),
                style: const TextStyle(color: Colors.white70, fontSize: 12,
                  fontWeight: FontWeight.w600)),
              Text('€$_monthlyPrice / month',
                style: const TextStyle(color: Colors.white, fontSize: 28,
                  fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(l.trialInfo(AppConstants.trialDays.toString()),
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ])),
          const Icon(Icons.arrow_forward_ios_rounded,
            color: Colors.white38, size: 18),
        ]),
      ),
      const SizedBox(height: 12),
      Text(l.planAutoDetected,
        style: TextStyle(color: Colors.grey[500], fontSize: 12)),
      const SizedBox(height: 32),
      ElevatedButton(
        onPressed: () => setState(() => _step = 2),
        child: Text(l.next)),
    ],
  );

  // ── Step 2: Email + PIN ───────────────────────────────────────────────
  Widget _step2(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(l.yourEmail),
      _field(_emailCtrl, 'name@company.com',
        keyboardType: TextInputType.emailAddress),
      const SizedBox(height: 16),
      _label(l.choosePin),
      _pinField(_pinCtrl, l.sixDigitPin),
      const SizedBox(height: 14),
      _label(l.confirmPin),
      _pinField(_confirmCtrl, l.sixDigitPin),
      if (_pinCtrl.text.isNotEmpty && _confirmCtrl.text.isNotEmpty &&
          _pinCtrl.text != _confirmCtrl.text)
        Padding(padding: const EdgeInsets.only(top: 8),
          child: Text(l.pinsDoNotMatch,
            style: const TextStyle(color: Colors.red))),
      if (_error != null) _errorBox(_error!),
      const SizedBox(height: 32),
      ElevatedButton(
        onPressed: _canStep2 ? _onStep2Done : null,
        child: _loading
            ? const SizedBox(width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(l.next)),
    ],
  );

  // ── Step 3: Card details (Stripe) ─────────────────────────────────────
  Widget _step3(AppLocalizations l) {
    final trialEnd = _trialEndsAt != null
        ? _formatDate(DateTime.parse(_trialEndsAt!)) : '14 days from now';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.blue[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.blue)),
          child: Row(children: [
            const Icon(Icons.info_outline_rounded, color: Colors.blue, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(l.trialCardMessage(trialEnd),
              style: const TextStyle(fontSize: 13))),
          ]),
        ),
        const SizedBox(height: 24),
        _label(l.cardDetails),
        const SizedBox(height: 8),
        CardFormField(
          controller: _cardCtrl,
          style: CardFormStyle(
            backgroundColor: Colors.grey[100]!,
            borderRadius: 10,
            borderColor: Colors.grey[300]!,
            textColor: const Color(0xFF1B3A5C),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.lock_rounded, size: 14, color: Colors.grey),
          const SizedBox(width: 4),
          Text(l.securePaymentHint,
            style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
        if (_error != null) _errorBox(_error!),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: !_loading ? _onCardDone : null,
          child: _loading
              ? const SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(l.startFreeTrial)),
        const SizedBox(height: 14),
        Center(child: Text(l.noChargeToday,
          style: const TextStyle(color: Colors.grey, fontSize: 12),
          textAlign: TextAlign.center)),
      ],
    );
  }

  // ── Step 4: Success ───────────────────────────────────────────────────
  Widget _step4(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Icon(Icons.check_circle_rounded, color: Colors.green, size: 56),
      const SizedBox(height: 20),
      Text(l.companyCreatedTitle,
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Text(l.saveCodesSubtitle, style: const TextStyle(color: Colors.grey)),
      const SizedBox(height: 28),
      _codeCard(l.yourCompanyCode, _companyCode ?? '', context,
        subtitle: l.companyCodeHint2),
      const SizedBox(height: 14),
      _codeCard(l.employeeRegistrationCode, _employeeCode ?? '', context,
        subtitle: l.employeeCodeHint),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.amber[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.amber)),
        child: Row(children: [
          const Icon(Icons.info_outline_rounded, color: Colors.amber),
          const SizedBox(width: 10),
          Expanded(child: Text(l.shareEmployeeCodeHint,
            style: const TextStyle(fontSize: 13))),
        ]),
      ),
      const SizedBox(height: 32),
      ElevatedButton(
        onPressed: () {
          final session = ref.read(sessionProvider);
          context.go(session?['orgType'] == 'employer'
              ? AppRoutes.employerHome : AppRoutes.contractorHome);
        },
        child: Text(l.done)),
    ],
  );

  // ── Helpers ───────────────────────────────────────────────────────────
  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)));

  Widget _field(TextEditingController c, String hint, {TextInputType? keyboardType}) =>
      TextField(controller: c, keyboardType: keyboardType,
        decoration: InputDecoration(hintText: hint),
        onChanged: (_) => setState(() {}));

  Widget _pinField(TextEditingController c, String hint) => TextField(
    controller: c, obscureText: true,
    keyboardType: TextInputType.number, maxLength: AppConstants.pinLength,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(hintText: hint, counterText: ''),
    onChanged: (_) => setState(() {}));

  Widget _radio(String label, String value, IconData icon) =>
      RadioListTile<String>(
        title: Row(children: [
          Icon(icon, size: 18, color: const Color(0xFF1B3A5C)),
          const SizedBox(width: 8), Text(label),
        ]),
        value: value, groupValue: _orgType,
        onChanged: (v) => setState(() => _orgType = v!),
        contentPadding: EdgeInsets.zero, dense: true);

  Widget _errorBox(String msg) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.red[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.red)),
      child: Text(msg, style: const TextStyle(color: Colors.red, fontSize: 13))));

  Widget _codeCard(String label, String value, BuildContext ctx, {String? subtitle}) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: const Color(0xFFF4F6F8),
          borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey,
                fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(fontSize: 22,
                fontWeight: FontWeight.w800, letterSpacing: 2)),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(fontSize: 11, color: Colors.grey[500])),
              ],
            ])),
          IconButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(content: Text(AppLocalizations.of(ctx).copied)));
            },
            icon: const Icon(Icons.copy_rounded)),
        ]));

  String _planLabel(String plan) {
    const names = {
      'starter': 'Starter (0–20)', 'basic': 'Basic (20–50)',
      'standard': 'Standard (50–100)', 'pro': 'Pro (100–150)',
      'business': 'Business (150–300)', 'enterprise': 'Enterprise (300+)',
    };
    return names[plan] ?? plan;
  }

  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2,'0')}/${d.month.toString().padLeft(2,'0')}/${d.year}';

  bool get _canStep2 =>
      _emailCtrl.text.contains('@') &&
      _pinCtrl.text.length == AppConstants.pinLength &&
      _pinCtrl.text == _confirmCtrl.text && !_loading;

  @override
  void dispose() {
    _orgNameCtrl.dispose(); _ownerCtrl.dispose(); _empCodeCtrl.dispose();
    _emailCtrl.dispose(); _pinCtrl.dispose(); _confirmCtrl.dispose();
    _cardCtrl.dispose(); super.dispose();
  }
}
