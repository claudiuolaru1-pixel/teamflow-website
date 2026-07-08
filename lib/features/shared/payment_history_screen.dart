import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:teamflow/l10n/generated/app_localizations.dart';
import '../../core/constants/app_constants.dart';

class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key});
  @override State<PaymentHistoryScreen> createState() => _PaymentHistoryState();
}

class _PaymentHistoryState extends State<PaymentHistoryScreen> {
  List<Map<String, dynamic>> _payments = [];
  bool _loading = true;
  double get _totalRevenue =>
      _payments.fold(0, (sum, p) => sum + ((p['amount'] as num?)?.toDouble() ?? 0));

  FirebaseFunctions get _fn =>
      FirebaseFunctions.instanceFor(region: AppConstants.functionsRegion);

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res  = await _fn.httpsCallable('getPaymentHistory').call({});
      final data = res.data as Map<String, dynamic>;
      setState(() {
        _payments = List<Map<String, dynamic>>.from(data['payments'] ?? []);
        _loading  = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _markSent(String paymentId) async {
    await _fn.httpsCallable('markInvoiceSent').call({'paymentId': paymentId});
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment History'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [

              // ── Summary bar ────────────────────────────────────────────
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B3A5C),
                  borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Total Received',
                      style: TextStyle(color: Colors.white60, fontSize: 12)),
                    Text('€${_totalRevenue.toStringAsFixed(2)}',
                      style: const TextStyle(color: Colors.white,
                        fontSize: 28, fontWeight: FontWeight.w800)),
                  ])),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${_payments.length} payments',
                      style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    Text('${_payments.where((p) => p['invoiceSent'] != true).length} invoices pending',
                      style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
                  ]),
                ]),
              ),

              // ── List ───────────────────────────────────────────────────
              Expanded(child: _payments.isEmpty
                  ? const Center(child: Text('No payments yet.',
                      style: TextStyle(color: Colors.grey)))
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _payments.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final p           = _payments[i];
                        final invoiceSent = p['invoiceSent'] == true;
                        final paidAt      = p['paidAt'] != null
                            ? DateTime.tryParse(p['paidAt'] as String) : null;
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: invoiceSent
                                  ? Colors.grey[200]! : Colors.orange[200]!,
                              width: invoiceSent ? 1 : 1.5)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(child: Text(p['orgName'] ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 15))),
                                Text('€${(p['amount'] as num?)?.toStringAsFixed(2) ?? '0'}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 16,
                                    color: Color(0xFF1B3A5C))),
                              ]),
                              const SizedBox(height: 4),
                              Row(children: [
                                Text(p['adminEmail'] ?? '',
                                  style: const TextStyle(
                                    color: Colors.grey, fontSize: 12)),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.blue[50],
                                    borderRadius: BorderRadius.circular(20)),
                                  child: Text(
                                    (p['plan'] as String?)?.toUpperCase() ?? '',
                                    style: const TextStyle(
                                      fontSize: 10, color: Colors.blue,
                                      fontWeight: FontWeight.w700))),
                              ]),
                              const SizedBox(height: 8),
                              Row(children: [
                                Icon(Icons.calendar_today_rounded,
                                  size: 12, color: Colors.grey[400]),
                                const SizedBox(width: 4),
                                Text(paidAt != null
                                    ? '${paidAt.day}/${paidAt.month}/${paidAt.year}' : '',
                                  style: const TextStyle(
                                    color: Colors.grey, fontSize: 12)),
                                const Spacer(),
                                if (!invoiceSent) ...[
                                  ElevatedButton.icon(
                                    onPressed: () => _markSent(p['paymentId'] as String),
                                    icon: const Icon(Icons.mark_email_read_rounded, size: 14),
                                    label: const Text('Invoice Sent',
                                      style: TextStyle(fontSize: 12)),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                      backgroundColor: Colors.orange)),
                                ] else
                                  Row(children: [
                                    const Icon(Icons.check_circle_rounded,
                                      size: 14, color: Colors.green),
                                    const SizedBox(width: 4),
                                    const Text('Invoice sent',
                                      style: TextStyle(
                                        color: Colors.green, fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                                  ]),
                              ]),
                            ]),
                        );
                      },
                    )),
            ]),
    );
  }
}
