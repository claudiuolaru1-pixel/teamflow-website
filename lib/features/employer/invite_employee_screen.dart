import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:teamflow/l10n/generated/app_localizations.dart';
import '../../core/constants/app_constants.dart';

class InviteEmployeeScreen extends StatefulWidget {
  const InviteEmployeeScreen({super.key});
  @override State<InviteEmployeeScreen> createState() => _InviteEmployeeState();
}

class _InviteEmployeeState extends State<InviteEmployeeScreen> {
  final _nameCtrl    = TextEditingController();
  final _contactCtrl = TextEditingController();
  bool _useEmail     = true;
  bool _loading      = false;
  String? _generatedCode;
  String? _inviteeName;

  FirebaseFunctions get _fn =>
      FirebaseFunctions.instanceFor(region: AppConstants.functionsRegion);

  Future<void> _sendInvite() async {
    setState(() => _loading = true);
    try {
      final result = await _fn.httpsCallable('inviteEmployee').call({
        'name':  _nameCtrl.text.trim(),
        'email': _useEmail ? _contactCtrl.text.trim() : null,
        'phone': !_useEmail ? _contactCtrl.text.trim() : null,
      });
      final data = result.data as Map<String, dynamic>;
      setState(() {
        _generatedCode = data['code'] as String;
        _inviteeName   = _nameCtrl.text.trim();
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
    } finally {
      setState(() => _loading = false);
    }
  }

  void _reset() => setState(() {
    _generatedCode = null; _inviteeName = null;
    _nameCtrl.clear(); _contactCtrl.clear();
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Invite Employee')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _generatedCode != null
              ? _successView(context)
              : _formView(l),
        ),
      ),
    );
  }

  Widget _formView(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('New Employee Invitation',
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      const Text('A personal invitation code will be generated for this employee.',
        style: TextStyle(color: Colors.grey, fontSize: 13)),
      const SizedBox(height: 28),
      _label("Employee's full name"),
      TextField(
        controller: _nameCtrl,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          hintText: 'John Smith',
          prefixIcon: Icon(Icons.person_rounded)),
        onChanged: (_) => setState(() {})),
      const SizedBox(height: 20),
      _label('Contact method'),
      Row(children: [
        Expanded(child: GestureDetector(
          onTap: () => setState(() => _useEmail = true),
          child: _contactChip('Email', Icons.email_rounded, _useEmail))),
        const SizedBox(width: 10),
        Expanded(child: GestureDetector(
          onTap: () => setState(() => _useEmail = false),
          child: _contactChip('Phone', Icons.phone_rounded, !_useEmail))),
      ]),
      const SizedBox(height: 14),
      _label(_useEmail ? l.yourEmail : 'Phone number'),
      TextField(
        controller: _contactCtrl,
        keyboardType: _useEmail ? TextInputType.emailAddress : TextInputType.phone,
        decoration: InputDecoration(
          hintText: _useEmail ? 'employee@example.com' : '+32 xxx xx xx xx',
          prefixIcon: Icon(_useEmail ? Icons.email_rounded : Icons.phone_rounded)),
        onChanged: (_) => setState(() {})),
      const SizedBox(height: 32),
      ElevatedButton.icon(
        onPressed: _canSend ? _sendInvite : null,
        icon: const Icon(Icons.send_rounded),
        label: _loading
            ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Text('Generate Invitation Code')),
    ],
  );

  Widget _successView(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Icon(Icons.check_circle_rounded, color: Colors.green, size: 52),
      const SizedBox(height: 16),
      Text('Invitation ready for $_inviteeName',
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      const Text('Share this code with the employee. It expires in 7 days.',
        style: TextStyle(color: Colors.grey)),
      const SizedBox(height: 28),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: const Color(0xFF1B3A5C),
          borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          const Text('PERSONAL INVITATION CODE',
            style: TextStyle(color: Colors.white60, fontSize: 11,
              fontWeight: FontWeight.w600, letterSpacing: 1)),
          const SizedBox(height: 8),
          Text(_generatedCode!,
            style: const TextStyle(color: Colors.white, fontSize: 32,
              fontWeight: FontWeight.w900, letterSpacing: 4)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _generatedCode!));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Code copied!')));
              },
              icon: const Icon(Icons.copy_rounded, size: 16, color: Colors.white),
              label: const Text('Copy', style: TextStyle(color: Colors.white)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.white38)))),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton.icon(
              onPressed: () {
                // Share via system share sheet
                // share_plus package can be added for this
              },
              icon: const Icon(Icons.share_rounded, size: 16, color: Colors.white),
              label: const Text('Share', style: TextStyle(color: Colors.white)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.white38)))),
          ]),
        ]),
      ),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.blue[50],
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.blue[200]!)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.info_outline_rounded, size: 16, color: Colors.blue),
            SizedBox(width: 6),
            Text('How it works', style: TextStyle(
              fontWeight: FontWeight.w600, color: Colors.blue, fontSize: 13)),
          ]),
          const SizedBox(height: 8),
          Text('1. Share the code with $_inviteeName\n'
            '2. They open TeamFlow → Join as Employee\n'
            '3. Enter the code → their details are pre-filled\n'
            '4. They set their PIN and they\'re in',
            style: const TextStyle(fontSize: 13, height: 1.6)),
        ]),
      ),
      const SizedBox(height: 24),
      OutlinedButton(
        onPressed: _reset,
        child: const Text('Invite another employee')),
    ],
  );

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)));

  Widget _contactChip(String label, IconData icon, bool selected) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      color: selected ? const Color(0xFF1B3A5C) : Colors.grey[100],
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: selected ? const Color(0xFF1B3A5C) : Colors.grey[300]!)),
    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 16, color: selected ? Colors.white : Colors.grey),
      const SizedBox(width: 6),
      Text(label, style: TextStyle(
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : Colors.grey[700])),
    ]),
  );

  bool get _canSend => _nameCtrl.text.isNotEmpty && _contactCtrl.text.isNotEmpty && !_loading;

  @override
  void dispose() { _nameCtrl.dispose(); _contactCtrl.dispose(); super.dispose(); }
}
