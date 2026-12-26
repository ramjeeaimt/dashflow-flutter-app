import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/task/task_status.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class TaskDetailsPage extends StatefulWidget {
  /// The task as the server sent it.
  final Map<dynamic, dynamic> task;

  /// Saves the change and says whether that worked.
  final Future<bool> Function({String? status, String? priority}) onChange;

  const TaskDetailsPage({
    super.key,
    required this.task,
    required this.onChange,
  });

  @override
  State<TaskDetailsPage> createState() => _TaskDetailsPageState();
}

class _TaskDetailsPageState extends State<TaskDetailsPage> {
  late TaskStatus _status = TaskStatus.of(widget.task);
  late String _priority = _text('priority').toLowerCase();
  bool _saving = false;

  String _text(String key) => (widget.task[key] ?? '').toString().trim();

  Future<void> _setStatus(TaskStatus status) async {
    if (_saving || status == _status) return;
    setState(() => _saving = true);
    final saved = await widget.onChange(status: status.key);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) _status = status;
    });
  }

  Future<void> _setPriority(String priority) async {
    if (_saving || priority == _priority) return;
    setState(() => _saving = true);
    final saved = await widget.onChange(priority: priority);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) _priority = priority;
    });
  }

  String get _due {
    final raw = widget.task['dueDate'] ?? widget.task['deadline'];
    final date = DateTime.tryParse('${raw ?? ''}')?.toLocal();
    return date == null
        ? 'No due date'
        : DateFormat('d MMM yyyy, hh:mm a').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final description = _text('description');
    final project = _text('projectName');
    final assignee = _text('assigneeName');
    final done = _status == TaskStatus.done;
    return Scaffold(
      appBar: AppBar(title: const Text('Task')),
      bottomNavigationBar: BottomAction(
        child: AppButton(
          done ? 'Reopen task' : 'Mark finished',
          busy: _saving,
          onPressed: () => _setStatus(done ? TaskStatus.todo : TaskStatus.done),
        ),
      ),
      body: ListView(
        padding: AppSpace.page,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: AppSpace.s,
                  runSpacing: AppSpace.s,
                  children: [
                    Pill(_status.label, _status.color),
                    if (_priority.isNotEmpty)
                      Pill(
                        '${UserSession.titleCase(_priority)} priority',
                        AppColors.priorityColor(_priority),
                      ),
                  ],
                ),
                Gap.m,
                Text(
                  _text('title').isEmpty ? 'Untitled task' : _text('title'),
                  style: AppText.title,
                ),
                Gap.xs,
                Text(
                  description.isEmpty ? 'No notes' : description,
                  style: AppText.body.tint(AppColors.mutedForeground),
                ),
              ],
            ),
          ),
          Gap.m,
          AppCard(
            child: Column(
              children: [
                AppField('Due', _due),
                AppField('Assigned to', assignee.isEmpty ? 'Nobody' : assignee),
                if (project.isNotEmpty) AppField('Project', project),
              ],
            ),
          ),
          Gap.xl,
          const FieldLabel('Status'),
          TwoColumns(
            children: [
              for (final status in TaskStatus.values)
                ChoiceCard(
                  title: status.label,
                  selected: status == _status,
                  onTap: () => _setStatus(status),
                ),
            ],
          ),
          // The server lets only its creator and managers change this.
          if (widget.task['canEdit'] == true) ...[
            Gap.xl,
            const FieldLabel('Priority'),
            Segmented<String>(
              options: taskPriorities,
              selected: _priority,
              onChanged: _setPriority,
            ),
          ],
        ],
      ),
    );
  }
}

const taskPriorities = {
  'low': 'Low',
  'medium': 'Medium',
  'high': 'High',
  'urgent': 'Urgent',
};
