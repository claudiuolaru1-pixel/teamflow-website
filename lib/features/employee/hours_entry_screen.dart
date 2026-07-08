import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:intl/intl.dart';
import 'package:teamflow/l10n/generated/app_localizations.dart';
import '../../core/constants/app_constants.dart';

class HoursEntryScreen extends ConsumerStatefulWidget {
  final String? editEntryId;
  final Map<String, dynamic>? existingEntry;
  const HoursEntryScreen({super.key, this.editEntryId, this.existingEntry});
  @override ConsumerState<HoursEntryScreen> createState() => _HoursEntryState();
}

class _HoursEntryState extends ConsumerState<HoursEntryScreen> {
  DateTime _selectedDate = DateTime.now();
  TimeOfDay? _checkIn;
  TimeOfDay? _checkOut;
  final _breakCtrl     = TextEditingController(text: '0');
  final _placeCtrl     = TextEditingController();
  final _notesCtrl     = TextEditingController();
  String _type         = 'work';
  bool _loading        = false;

  FirebaseFunctions get _fn =>
      FirebaseFunctions.instanceFor(region: AppConstants.functionsRegion);

  double get _calculatedHours {
    if (_checkIn == null || _checkOut == null || _type != 'work') return 0;
    final inMins  = _checkIn!.hour * 60 + _checkIn!.minute;
    final outMins = _checkOut!.hour * 60 + _checkOut!.minute;
    final breakM  = int.tryParse(_breakCtrl.text) ?? 0;
    return ((outMins - inMins - breakM) / 60).clamp(0, 24);
  }

  double get _overtime => (_calculatedHours - AppConstants.overtimeDailyHrs).clamp(0, 24);

  @override
  void initState() {
    super.initState();
    if (widget.existingEntry != null) {
      final e = widget.existingEntry!;
      _selectedDate = DateTime.tryParse(e['date'] ?? '') ?? DateTime.now();
      _type         = e['type'] ?? 'work';
      _placeCtrl.text = e['placeOfWork'] ?? '';
      _notesCtrl.text = e['notes'] ?? '';
      _breakCtrl.text = '${e['breakMinutes'] ?? 0}';
      if (e['checkInTime'] != null) {
        final p = (e['checkInTime'] as String).split(':');
        _checkIn = TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
      }
      if (e['checkOutTime'] != null) {
        final p = (e['checkOutTime'] as String).split(':');
        _checkOut = TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
      }
    }
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 60)),
      lastDate: DateTime.now());
    if (d != null) setState(() => _selectedDate = d);
  }

  Future<void> _pickTime(bool isCheckIn) async {
    final t = await showTimePicker(context: context,
      initialTime: isCheckIn
          ? (_checkIn ?? const TimeOfDay(hour: 8, minute: 0))
          : (_checkOut ?? const TimeOfDay(hour: 17, minute: 0)));
    if (t != null) setState(() {
      if (isCheckIn) _checkIn = t; else _checkOut = t;
    });
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
      final data = {
        'date':         dateStr,
        'checkInTime':  _checkIn  != null ? _formatTime(_checkIn!)  : null,
        'checkOutTime': _checkOut != null ? _formatTime(_checkOut!) : null,
        'breakMinutes': int.tryParse(_breakCtrl.text) ?? 0,
        'placeOfWork':  _placeCtrl.text.trim(),
        'notes':        _notesCtrl.text.trim(),
        'type':         _type,
      };
      if (widget.editEntryId != null) {
        await _fn.httpsCallable('updateHours').call({...data, 'entryId': widget.editEntryId});
      } else {
        await _fn.httpsCallable('logHours').call(data);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).hoursLogged)));
    } catch (e) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()),
          backgroundColor: Colors.red));
    }
  }

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l   = AppLocalizations.of(context);
    final fmt = DateFormat('EEEE, d MMMM yyyy');

    return Scaffold(
      appBar: AppBar(title: Text(widget.editEntryId != null ? l.editHours : l.logHoursTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

            // ── Date ────────────────────────────────────────────────────
            _sectionLabel(l.date),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: _boxDecor(),
                child: Row(children: [
                  const Icon(Icons.calendar_today_rounded,
                    size: 18, color: Color(0xFF1B3A5C)),
                  const SizedBox(width: 10),
                  Text(fmt.format(_selectedDate),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  const Icon(Icons.arrow_drop_down_rounded, color: Colors.grey),
                ]),
              ),
            ),

            const SizedBox(height: 20),

            // ── Type ─────────────────────────────────────────────────────
            _sectionLabel('Entry type'),
            Row(children: [
              _typeChip(l.work, 'work', Icons.work_rounded),
              const SizedBox(width: 8),
              _typeChip(l.absent, 'absent', Icons.event_busy_rounded),
              const SizedBox(width: 8),
              _typeChip(l.sick, 'sick', Icons.sick_rounded),
            ]),

            if (_type == 'work') ...[
              const SizedBox(height: 20),

              // ── Check-in / Check-out ─────────────────────────────────
              _sectionLabel('Working hours'),
              Row(children: [
                Expanded(child: _timeButton(
                  label: 'Check in',
                  time: _checkIn,
                  icon: Icons.login_rounded,
                  onTap: () => _pickTime(true))),
                const SizedBox(width: 12),
                Expanded(child: _timeButton(
                  label: 'Check out',
                  time: _checkOut,
                  icon: Icons.logout_rounded,
                  onTap: () => _pickTime(false))),
              ]),

              const SizedBox(height: 14),

              // ── Break ────────────────────────────────────────────────
              _sectionLabel('Break (minutes)'),
              TextField(
                controller: _breakCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  hintText: '0', prefixIcon: Icon(Icons.free_breakfast_rounded)),
                onChanged: (_) => setState(() {})),

              // ── Hours summary ────────────────────────────────────────
              if (_checkIn != null && _checkOut != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _overtime > 0 ? Colors.orange[50] : Colors.green[50],
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _overtime > 0 ? Colors.orange : Colors.green)),
                  child: Row(children: [
                    Icon(_overtime > 0
                        ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
                      color: _overtime > 0 ? Colors.orange : Colors.green),
                    const SizedBox(width: 10),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${l.totalHours}: ${_calculatedHours.toStringAsFixed(1)}h',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                      if (_overtime > 0)
                        Text('${l.overtimeFlag}: ${_overtime.toStringAsFixed(1)}h',
                          style: const TextStyle(color: Colors.orange)),
                    ]),
                  ]),
                ),
              ],
            ],

            const SizedBox(height: 20),

            // ── Place of work ────────────────────────────────────────────
            _sectionLabel(l.location),
            TextField(
              controller: _placeCtrl,
              decoration: InputDecoration(
                hintText: l.placeOfWorkHint,
                prefixIcon: const Icon(Icons.location_on_rounded))),

            const SizedBox(height: 16),

            // ── Notes ────────────────────────────────────────────────────
            _sectionLabel(l.notes),
            TextField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: l.notesHint,
                alignLabelWithHint: true)),

            const SizedBox(height: 32),

            ElevatedButton(
              onPressed: _canSubmit && !_loading ? _submit : null,
              child: _loading
                  ? const SizedBox(width: 20, height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(widget.editEntryId != null ? l.save : l.submitHours)),
          ]),
        ),
      ),
    );
  }

  Widget _sectionLabel(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(t, style: const TextStyle(
      fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF1B3A5C))));

  Widget _typeChip(String label, String value, IconData icon) => Expanded(
    child: GestureDetector(
      onTap: () => setState(() => _type = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: _type == value ? const Color(0xFF1B3A5C) : Colors.grey[100],
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _type == value ? const Color(0xFF1B3A5C) : Colors.grey[300]!)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18,
            color: _type == value ? Colors.white : Colors.grey[600]),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(
            fontSize: 11, fontWeight: FontWeight.w600,
            color: _type == value ? Colors.white : Colors.grey[600])),
        ]),
      ),
    ),
  );

  Widget _timeButton({
    required String label, required TimeOfDay? time,
    required IconData icon, required VoidCallback onTap}) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: _boxDecor(highlight: time != null),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 14,
                color: time != null ? const Color(0xFF1B3A5C) : Colors.grey),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(
                fontSize: 11, color: Colors.grey[600])),
            ]),
            const SizedBox(height: 4),
            Text(time != null ? _formatTime(time) : '--:--',
              style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800,
                color: time != null ? const Color(0xFF1B3A5C) : Colors.grey[400])),
          ]),
        ),
      );

  BoxDecoration _boxDecor({bool highlight = false}) => BoxDecoration(
    color: highlight ? const Color(0xFFEAF0F8) : Colors.grey[100],
    borderRadius: BorderRadius.circular(10),
    border: Border.all(
      color: highlight ? const Color(0xFF1B3A5C) : Colors.grey[300]!));

  bool get _canSubmit {
    if (_type == 'absent' || _type == 'sick') return true;
    return _checkIn != null && _checkOut != null && _placeCtrl.text.isNotEmpty;
  }

  @override
  void dispose() {
    _breakCtrl.dispose(); _placeCtrl.dispose(); _notesCtrl.dispose();
    super.dispose();
  }
}
