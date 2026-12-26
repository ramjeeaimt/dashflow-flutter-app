import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/requests/date_range_fields.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class NewWfhScreen extends StatefulWidget {
  const NewWfhScreen({super.key});

  @override
  State<NewWfhScreen> createState() => _NewWfhScreenState();
}

class _NewWfhScreenState extends State<NewWfhScreen> {
  final _reason = TextEditingController();
  bool _manyDays = false;
  DateTime? _from;
  DateTime? _to;
  bool _sending = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reason.text.trim();
    final missing =
        DateRangeFields.missing(_manyDays, _from, _to) ??
        (reason.isEmpty ? 'Please write a reason.' : null);
    if (missing != null) {
      showMessage(context, missing, error: true);
      return;
    }
    final format = DateFormat('yyyy-MM-dd');
    setState(() => _sending = true);
    try {
      final session = await UserSession.load();
      if (session == null) throw const ApiException('Please sign in again.');
      await ApiService.requestWorkFromHome(
        employeeId: session.id,
        startDate: format.format(_from!),
        endDate: format.format(_manyDays ? _to! : _from!),
        reason: reason,
      );
      if (!mounted) return;
      showMessage(context, 'Request sent for approval.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showMessage(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ask to work from home')),
    bottomNavigationBar: BottomAction(
      child: AppButton('Send request', busy: _sending, onPressed: _submit),
    ),
    body: ListView(
      padding: AppSpace.page,
      children: [
        const FieldLabel('Duration'),
        Segmented<bool>(
          options: const {false: 'One day', true: 'Many days'},
          selected: _manyDays,
          onChanged: (v) => setState(() {
            _manyDays = v;
            _to = null;
          }),
        ),
        Gap.xl,
        DateRangeFields(
          manyDays: _manyDays,
          from: _from,
          to: _to,
          onChanged: (from, to) => setState(() {
            _from = from;
            _to = to;
          }),
        ),
        Gap.xl,
        const FieldLabel('Reason'),
        TextField(
          controller: _reason,
          maxLength: 300,
          minLines: 3,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Why do you want to work from home?',
          ),
        ),
        Gap.s,
        const Text(
          'Once HR approves it, you can check in from home on these days.',
          style: AppText.caption,
        ),
      ],
    ),
  );
}
