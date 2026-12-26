import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/core/notifications/task_alarm.dart';
import 'package:dashflow/features/employees/models/employee_model.dart';
import 'package:dashflow/features/task/task_details.dart';
import 'package:dashflow/features/task/task_status.dart';
import 'package:dashflow/shared/ui/app_picker_sheet.dart';
import 'package:dashflow/shared/ui/app_ui.dart';

class TaskPage extends StatefulWidget {
  final String? focusTaskId;
  const TaskPage({super.key, this.focusTaskId});

  @override
  State<TaskPage> createState() => _TaskPageState();
}

class _TaskPageState extends State<TaskPage> {
  List<dynamic> _tasks = [];
  bool _isLoading = true;
  String? _error;
  String? _companyId;
  String? _employeeId; // current user's employee id, for assign-to-self

  final titleController = TextEditingController();
  final subtitleController = TextEditingController();
  String _newPriority = 'medium';
  DateTime? _dueDate;
  bool _submitting = false;
  String? _sheetError;
  bool _openedFocus = false;
  bool _canCreate = false;
  bool _seesTeam = false;
  bool _seesProjects = false;

  // For the new task.
  AppOption? _assignee;
  AppOption? _project;

  /// The step to show, or null for all.
  TaskStatus? _filter;

  @override
  void initState() {
    super.initState();
    _loadCompanyAndTasks();
  }

  Future<void> _loadCompanyAndTasks() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final session = await UserSession.load();
      if (session == null) {
        throw const ApiException(
          'Your session has expired. Please sign in again.',
        );
      }
      if (session.companyId == null) {
        throw const ApiException('No company is linked to your account.');
      }
      _companyId = session.companyId;
      _canCreate = session.can('create', 'task');
      _seesTeam = session.seesTeam;
      _seesProjects = session.can('read', 'project');

      // Resolve the current employee id once so new tasks can be assigned to
      // the person creating them. Failure here is non-fatal.
      if (_employeeId == null) {
        try {
          final mine = await ApiService.getMyEmployee(session.id);
          _employeeId = mine?['id']?.toString();
        } catch (_) {
          /* ignore — assignment just stays empty */
        }
      }

      final fetchedTasks = await ApiService.fetchTasksByCompany(_companyId!);
      if (!mounted) return;
      setState(
        // The server also sends an employee the tasks of colleagues in the same
        // project. Only those who lead the team need them here.
        () => _tasks = _seesTeam
            ? fetchedTasks
            : fetchedTasks.where((t) => isTaskOf(session.id, t)).toList(),
      );
      _openFocusedTask(fetchedTasks);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _isTaskCompleted(dynamic task) => TaskStatus.of(task) == TaskStatus.done;

  /// Returns whether the server saved the change.
  Future<bool> _change(dynamic task, {String? status, String? priority}) async {
    final taskId = task['id'];
    if (taskId == null) return false;

    final before = {'status': task['status'], 'priority': task['priority']};
    setState(() {
      if (status != null) task['status'] = status;
      if (priority != null) task['priority'] = priority;
    });
    try {
      await ApiService.updateTask(
        taskId: taskId.toString(),
        status: status,
        priority: priority,
      );
    } catch (e) {
      if (mounted) setState(() => task.addAll(before));
      _showSnack(e.toString(), isError: true);
      return false;
    }
    if (status != null) await TaskAlarm.onTaskStatusChanged();
    return true;
  }

  /// [setSheet] redraws the open sheet, which this page's setState does not.
  Future<void> _addTask(BuildContext sheetContext, StateSetter setSheet) async {
    void fail(String message) => setSheet(() => _sheetError = message);

    final title = titleController.text.trim();
    if (title.isEmpty) return fail('Please give the task a title.');
    if (_companyId == null) {
      return fail('Your session is still loading. Try again in a moment.');
    }
    if (_dueDate != null && !_dueDate!.isAfter(DateTime.now())) {
      return fail('The due time has already passed. Please pick a later one.');
    }

    setSheet(() {
      _submitting = true;
      _sheetError = null;
    });
    try {
      await ApiService.createTask(
        title: title,
        description: subtitleController.text.trim(),
        companyId: _companyId!,
        status: TaskStatus.todo.key,
        priority: _newPriority,
        // Mine unless it was handed to someone else.
        assigneeId: _assignee?.id ?? _employeeId,
        projectId: _project?.id,
        // With time and zone: a bare date means 05:30 in India.
        dueDate: _dueDate?.toUtc().toIso8601String(),
      );

      titleController.clear();
      subtitleController.clear();
      _newPriority = 'medium';
      _dueDate = null;
      _assignee = null;
      _project = null;

      if (sheetContext.mounted) Navigator.pop(sheetContext);
      _showSnack('Task created.', isError: false);
      await TaskAlarm.pull(presentIfActive: true);
      await _loadCompanyAndTasks();
    } catch (e) {
      if (sheetContext.mounted) {
        fail(e.toString());
      } else {
        _showSnack(e.toString(), isError: true);
      }
    } finally {
      _submitting = false;
      if (sheetContext.mounted) setSheet(() {});
    }
  }

  void _showSnack(String msg, {required bool isError}) {
    if (mounted) showMessage(context, msg, error: isError);
  }

  /// A notification may point to a task that is not in the list.
  void _openFocusedTask(List<dynamic> all) {
    final id = widget.focusTaskId;
    if (_openedFocus || id == null || id.isEmpty) return;
    dynamic match;
    for (final task in all) {
      final taskId = (task['id'] ?? task['_id'])?.toString();
      if (taskId == id) {
        match = task;
        break;
      }
    }
    if (match == null) return;
    _openedFocus = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openDetails(match);
    });
  }

  void _openDetails(dynamic task) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => TaskDetailsPage(
        task: task,
        onChange: ({status, priority}) =>
            _change(task, status: status, priority: priority),
      ),
    ),
  );

  static AppOption _option(dynamic id, String title, [String subtitle = '']) =>
      (id: '$id', title: title, subtitle: subtitle);

  Future<void> _pickAssignee(StateSetter setSheet) async {
    final picked = await pickOne(
      context,
      title: 'Assign to',
      load: () async => [
        for (final person in EmployeeModel.parse(
          await ApiService.getEmployees(),
        ))
          _option(person.id, person.fullName, person.designation),
      ],
    );
    if (picked != null && mounted) setSheet(() => _assignee = picked);
  }

  Future<void> _pickProject(StateSetter setSheet) async {
    final picked = await pickOne(
      context,
      title: 'Project',
      load: () async => [
        for (final project in (await ApiService.getProjects(
          _companyId!,
        )).whereType<Map>())
          _option(project['id'], '${project['projectName'] ?? 'Project'}'),
      ],
    );
    if (picked != null && mounted) setSheet(() => _project = picked);
  }

  /// What was picked, with a button to take it back.
  Widget _pickerField(
    IconData icon,
    AppOption? value,
    String none, {
    required VoidCallback onTap,
    required VoidCallback onClear,
  }) => PickerField(
    icon: icon,
    text: value?.title ?? none,
    placeholder: value == null,
    onTap: onTap,
    trailing: value == null ? null : _clearButton('Clear', onClear),
  );

  Widget _clearButton(String tooltip, VoidCallback onPressed) => IconButton(
    onPressed: onPressed,
    icon: const Icon(Icons.close_rounded, size: AppSize.iconSmall),
    tooltip: tooltip,
  );

  String _dueLabel(DateTime date) => DateFormat('d MMM, hh:mm a').format(date);

  Future<void> _pickDueDate(StateSetter setSheet) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: now,
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: _dueDate == null
          ? const TimeOfDay(hour: 18, minute: 0)
          : TimeOfDay.fromDateTime(_dueDate!),
    );
    if (time == null || !mounted) return;
    setSheet(() {
      _sheetError = null;
      _dueDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        time.hour,
        time.minute,
      );
    });
  }

  void _showAddTaskSheet() {
    _dueDate = null;
    _sheetError = null;
    showAppSheet<void>(
      context,
      (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => AppSheet(
          title: 'New task',
          children: [
            TextField(
              controller: titleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'What needs doing?'),
            ),
            Gap.m,
            TextField(
              controller: subtitleController,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Notes (optional)'),
            ),
            Gap.l,
            const FieldLabel('Priority'),
            Segmented<String>(
              options: taskPriorities,
              selected: _newPriority,
              onChanged: (v) => setSheet(() => _newPriority = v),
            ),
            Gap.l,
            const FieldLabel('Due'),
            PickerField(
              icon: Icons.alarm_rounded,
              text: _dueDate == null ? 'No reminder' : _dueLabel(_dueDate!),
              placeholder: _dueDate == null,
              onTap: () => _pickDueDate(setSheet),
              trailing: _dueDate == null
                  ? null
                  : _clearButton(
                      'No reminder',
                      () => setSheet(() => _dueDate = null),
                    ),
            ),
            Gap.s,
            const Text(
              'When it is due, the phone rings until the task is finished.',
              style: AppText.caption,
            ),
            if (_seesTeam) ...[
              Gap.l,
              const FieldLabel('Assign to'),
              _pickerField(
                Icons.person_outline_rounded,
                _assignee,
                'Me',
                onTap: () => _pickAssignee(setSheet),
                onClear: () => setSheet(() => _assignee = null),
              ),
            ],
            if (_seesProjects) ...[
              Gap.l,
              const FieldLabel('Project'),
              _pickerField(
                Icons.folder_outlined,
                _project,
                'None',
                onTap: () => _pickProject(setSheet),
                onClear: () => setSheet(() => _project = null),
              ),
            ],
            if (_sheetError != null) ...[Gap.m, InlineNote(_sheetError!)],
            Gap.l,
            AppButton(
              'Create task',
              busy: _submitting,
              onPressed: () => _addTask(sheetContext, setSheet),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    titleController.dispose();
    subtitleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final steps = {
      for (final step in TaskStatus.values)
        step: _tasks.where((t) => TaskStatus.of(t) == step).toList(),
    };
    final filter = _filter;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasks'),
        actions: [
          if (_canCreate)
            AppButton(
              'New task',
              icon: Icons.add_rounded,
              kind: AppButtonKind.soft,
              small: true,
              onPressed: _showAddTaskSheet,
            ),
        ],
      ),
      body: AppListBody(
        onRefresh: _loadCompanyAndTasks,
        loading: _isLoading,
        error: _error,
        empty: _tasks.isEmpty
            ? EmptyState(
                icon: Icons.task_alt_rounded,
                title: 'No tasks yet',
                hint: _canCreate ? 'Tap New task to add one.' : null,
              )
            : null,
        slivers: [
          SliverToBoxAdapter(
            child: _buildProgress(steps[TaskStatus.done]!.length),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpace.m),
              child: StatStrip(
                [
                  for (final MapEntry(key: step, value: tasks) in steps.entries)
                    ('${tasks.length}', step.label, step.color),
                ],
                selected: filter?.index,
                onTap: (i) => setState(
                  () => _filter = filter?.index == i
                      ? null
                      : TaskStatus.values[i],
                ),
              ),
            ),
          ),
          if (filter != null && steps[filter]!.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: Icons.task_alt_rounded,
                title: 'Nothing in "${filter.label}"',
              ),
            ),
          for (final MapEntry(key: step, value: tasks) in steps.entries)
            if (tasks.isNotEmpty && (filter == null || filter == step)) ...[
              SliverToBoxAdapter(child: SectionHeader(step.label)),
              AppSliverGroup(
                count: tasks.length,
                builder: (_, i) => _buildTask(tasks[i]),
              ),
            ],
        ],
      ),
    );
  }

  Widget _buildProgress(int done) {
    final left = _tasks.length - done;
    return BrandCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  left == 0
                      ? 'All tasks finished'
                      : left == 1
                      ? '1 task left'
                      : '$left tasks left',
                  style: AppText.title.tint(AppColors.primaryForeground),
                ),
              ),
              Pill.onBrand('$done of ${_tasks.length} done'),
            ],
          ),
          Gap.l,
          ProgressLine(done / _tasks.length, onBrand: true),
        ],
      ),
    );
  }

  Widget _buildTask(dynamic task) {
    final completed = _isTaskCompleted(task);
    final raw = (task['dueDate'] ?? task['deadline'])?.toString();
    final due = raw == null ? null : DateTime.tryParse(raw)?.toLocal();
    final overdue = !completed && due != null && due.isBefore(DateTime.now());
    final priority = task['priority']?.toString() ?? '';

    return AppRow(
      leading: SizedBox.square(
        dimension: AppSpace.xxl,
        child: Checkbox(
          value: completed,
          onChanged: (v) => _change(
            task,
            status: (v ?? false ? TaskStatus.done : TaskStatus.todo).key,
          ),
        ),
      ),
      title: task['title']?.toString() ?? 'Untitled task',
      titleStyle: completed
          ? AppText.strong.copyWith(
              color: AppColors.mutedForeground,
              fontWeight: FontWeight.w500,
              decoration: TextDecoration.lineThrough,
            )
          : null,
      subtitle: [
        due == null ? 'No due date' : 'Due ${_dueLabel(due)}',
        // Whose it is only matters when it is not one's own.
        if (task['isMine'] != true) ?task['assigneeName'],
      ].join(' · '),

      trailing: completed
          ? null
          : overdue
          ? const Pill('Overdue', AppColors.error)
          : priority.isEmpty
          ? null
          : Pill(
              UserSession.titleCase(priority),
              AppColors.priorityColor(priority),
            ),
      onTap: () => _openDetails(task),
    );
  }
}
