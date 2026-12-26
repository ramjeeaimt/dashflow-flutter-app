import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/requests/date_range_fields.dart';
import 'package:dashflow/shared/ui/app_ui.dart';

/// A leave type to choose from. [id] is null for the built-in fallback list.
class _LeaveOption {
  final String? id;
  final String name;
  final num? available;
  const _LeaveOption(this.name, {this.id, this.available});
}

enum _Duration { fullDay, halfDay, manyDays }

class NewLeaveScreen extends StatefulWidget {
  const NewLeaveScreen({super.key});

  @override
  State<NewLeaveScreen> createState() => _NewLeaveScreenState();
}

class _NewLeaveScreenState extends State<NewLeaveScreen> {
  List<_LeaveOption> _options = const [];
  _LeaveOption? _selected;
  bool _submitting = false;

  _Duration _duration = _Duration.fullDay;
  DateTime? _from;
  DateTime? _to;
  final TextEditingController reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadLeaveTypes();
  }

  /// The company's own leave types with the days left. When the server has
  /// none or cannot be asked, the common names are offered instead.
  Future<void> _loadLeaveTypes() async {
    var options = <_LeaveOption>[];
    try {
      final balances = await ApiService.getMyLeaveBalances();
      options = balances
          .whereType<Map>()
          .where((b) => b['leaveTypeId'] != null && b['name'] != null)
          .map(
            (b) => _LeaveOption(
              '${b['name']}',
              id: '${b['leaveTypeId']}',
              available: num.tryParse('${b['available']}'),
            ),
          )
          .toList();
    } catch (e) {
      debugPrint('Leave types unavailable: $e');
    }
    if (options.isEmpty) {
      options = const [
        _LeaveOption('Casual'),
        _LeaveOption('Sick'),
        _LeaveOption('Earned'),
        _LeaveOption('Maternity'),
      ];
    }
    if (!mounted) return;
    setState(() {
      _options = options;
      _selected = options.first;
    });
  }

  @override
  void dispose() {
    reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final manyDays = _duration == _Duration.manyDays;
    return Scaffold(
      appBar: AppBar(title: const Text('Apply for leave')),
      bottomNavigationBar: BottomAction(
        child: AppButton('Send request', busy: _submitting, onPressed: _submit),
      ),
      body: ListView(
        padding: AppSpace.page,
        children: [
          const FieldLabel('Leave type'),
          if (_options.isEmpty)
            const Center(child: CircularProgressIndicator())
          else
            TwoColumns(
              children: [for (final option in _options) _typeChip(option)],
            ),
          Gap.xl,
          const FieldLabel('Duration'),
          Segmented<_Duration>(
            options: const {
              _Duration.fullDay: 'Full day',
              _Duration.halfDay: 'Half day',
              _Duration.manyDays: 'Many days',
            },
            selected: _duration,
            onChanged: (v) => setState(() {
              _duration = v;
              _to = null;
            }),
          ),
          Gap.xl,
          DateRangeFields(
            manyDays: manyDays,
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
            controller: reasonController,
            maxLength: 300,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Why do you need this leave?',
            ),
          ),
        ],
      ),
    );
  }

  Widget _typeChip(_LeaveOption option) => ChoiceCard(
    title: option.name,
    subtitle: option.available == null ? null : '${option.available} left',
    selected: identical(_selected, option),
    onTap: () => setState(() => _selected = option),
  );

  Future<void> _submit() async {
    final manyDays = _duration == _Duration.manyDays;
    final option = _selected;
    final from = _from;
    final to = manyDays ? _to : from;
    final reason = reasonController.text.trim();
    final String? missing = option == null
        ? 'Please choose a leave type.'
        : DateRangeFields.missing(manyDays, from, to) ??
              (reason.isEmpty ? 'Please write a reason.' : null);
    if (missing != null) {
      showMessage(context, missing, error: true);
      return;
    }

    final format = DateFormat('yyyy-MM-dd');
    setState(() => _submitting = true);
    try {
      final session = await UserSession.load();
      if (session == null) {
        throw const ApiException('Please sign in again.');
      }
      await ApiService.applyLeave(
        employeeId: session.id,
        leaveType: option!.name,
        leaveTypeId: option.id,
        startDate: format.format(from!),
        endDate: format.format(to!),
        reason: reason,
        halfDay: _duration == _Duration.halfDay,
      );
      if (!mounted) return;
      showMessage(context, 'Leave request sent for approval.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showMessage(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}
