import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// One day, or the first and the last day when [manyDays].
class DateRangeFields extends StatelessWidget {
  final bool manyDays;
  final DateTime? from;
  final DateTime? to;
  final void Function(DateTime? from, DateTime? to) onChanged;
  const DateRangeFields({
    super.key,
    required this.manyDays,
    required this.from,
    required this.to,
    required this.onChanged,
  });

  /// What is still missing, or null when the days are complete.
  static String? missing(bool manyDays, DateTime? from, DateTime? to) =>
      from != null && (!manyDays || to != null)
      ? null
      : manyDays
      ? 'Please choose the first and the last day.'
      : 'Please choose a date.';

  Future<DateTime?> _pick(
    BuildContext context,
    DateTime first,
    DateTime? current,
  ) => showDatePicker(
    context: context,
    initialDate: current ?? first,
    firstDate: first,
    lastDate: DateTime.now().add(const Duration(days: 365)),
  );

  Future<void> _pickFrom(BuildContext context) async {
    final picked = await _pick(context, DateTime.now(), from);
    if (picked == null) return;
    onChanged(picked, to != null && to!.isBefore(picked) ? null : to);
  }

  Future<void> _pickTo(BuildContext context) async {
    final first = from;
    if (first == null) {
      showMessage(context, 'Please choose the first day.', error: true);
      return;
    }
    final picked = await _pick(context, first, to);
    if (picked != null) onChanged(first, picked);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FieldLabel(manyDays ? 'From and to' : 'Date'),
      Row(
        children: [
          Expanded(
            child: _field(
              from,
              manyDays ? 'From' : 'Choose',
              () => _pickFrom(context),
            ),
          ),
          if (manyDays) ...[
            Gap.s,
            Expanded(child: _field(to, 'To', () => _pickTo(context))),
          ],
        ],
      ),
    ],
  );

  Widget _field(DateTime? date, String hint, VoidCallback onTap) => PickerField(
    icon: Icons.calendar_today_outlined,
    text: date == null ? hint : DateFormat('E, d MMM').format(date),
    placeholder: date == null,
    onTap: onTap,
  );
}
