import 'package:flutter/material.dart';
import 'package:dashflow/core/theme/app_colors.dart';

class TaskDetailsPage extends StatelessWidget {
  final String title;
  final String description;
  final bool completed;
  final String? priority;
  final String? dueDate;
  final String? assigneeName;
  final ValueChanged<bool>? onStatusChanged;
  const TaskDetailsPage({
    super.key,
    required this.title,
    required this.description,
    required this.completed,
    this.priority,
    this.dueDate,
    this.assigneeName,
    this.onStatusChanged,
  });

  static const _months = [
    '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  String get _formattedDue {
    if (dueDate == null || dueDate!.isEmpty || dueDate == 'null') return 'No due date';
    try {
      final d = DateTime.parse(dueDate!).toLocal();
      final h = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
      final ampm = d.hour >= 12 ? 'PM' : 'AM';
      return '${_months[d.month]} ${d.day}, ${d.year} · ${h.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} $ampm';
    } catch (_) {
      return dueDate!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activePriority = (priority == null || priority!.isEmpty || priority == 'null')
        ? 'medium'
        : priority!;
    final assignee = (assigneeName != null &&
            assigneeName!.trim().isNotEmpty &&
            assigneeName != 'null')
        ? assigneeName!
        : 'Unassigned';
    final priorityColor = AppColors.priorityColor(activePriority);
    final statusColor = completed ? AppColors.success : AppColors.warning;

    return Scaffold(
      appBar: AppBar(title: const Text('Task details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _pill(completed ? 'Completed' : 'Pending', statusColor),
                      const SizedBox(width: 8),
                      _pill(
                        '${activePriority[0].toUpperCase()}${activePriority.substring(1)} priority',
                        priorityColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.foreground,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _sectionLabel('Description'),
            const SizedBox(height: 8),
            _card(
              child: Text(
                description.trim().isEmpty ? 'No description provided.' : description,
                style: const TextStyle(
                  fontSize: 14.5,
                  color: AppColors.mutedForeground,
                  height: 1.55,
                ),
              ),
            ),
            if (onStatusChanged != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () => onStatusChanged!(!completed),
                  icon: Icon(completed ? Icons.refresh_rounded : Icons.check_rounded),
                  label: Text(completed ? 'Reopen task' : 'Mark finished'),
                ),
              ),
              if (!completed)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'The ringing reminder stops once this task is finished.',
                    style: TextStyle(color: AppColors.mutedForeground, fontSize: 12),
                  ),
                ),
            ],
            const SizedBox(height: 20),
            _sectionLabel('Details'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _infoCard(Icons.calendar_today_rounded, 'Due date', _formattedDue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _infoCard(Icons.person_outline_rounded, 'Assignee', assignee),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.foreground,
        ),
      );

  Widget _card({required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: child,
      );

  Widget _pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
        ),
      );

  Widget _infoCard(IconData icon, String label, String value) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: AppColors.primary, size: 17),
            ),
            const SizedBox(height: 12),
            Text(label,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.mutedForeground)),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.foreground),
            ),
          ],
        ),
      );
}
