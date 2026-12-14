import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/notifications/task_alarm.dart';
import 'package:dashflow/core/theme/app_colors.dart';
import 'package:dashflow/features/task/task_details.dart';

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
  bool _openedFocus = false;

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
      final prefs = await SharedPreferences.getInstance();
      final userStr = prefs.getString('user');
      if (userStr == null) {
        throw Exception('Your session has expired. Please sign in again.');
      }

      final user = jsonDecode(userStr);
      final companyId =
          user['companyId'] ?? (user['company'] != null ? user['company']['id'] : null);
      if (companyId == null) {
        throw Exception('No company is linked to your account.');
      }
      _companyId = companyId.toString();

      // Resolve the current employee id once so new tasks can be assigned to
      // the person creating them. Failure here is non-fatal.
      if (_employeeId == null && user['id'] != null) {
        try {
          final mine = await ApiService.getEmployees(userId: user['id'].toString());
          if (mine.isNotEmpty) _employeeId = (mine.first['id']).toString();
        } catch (_) {/* ignore — assignment just stays empty */}
      }

      final fetchedTasks = await ApiService.fetchTasksByCompany(_companyId!);
      if (!mounted) return;
      setState(() => _tasks = fetchedTasks);
      _openFocusedTask();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  int get completedTasks => _tasks.where(_isTaskCompleted).length;

  bool _isTaskCompleted(dynamic task) {
    final status = (task['status'] ?? '').toString().toUpperCase();
    return status == 'COMPLETED' || status == 'COMPLETE' || status == 'DONE';
  }

  Future<void> _toggleTaskStatus(dynamic task, bool? value) async {
    if (value == null) return;
    final taskId = task['id'] ?? task['_id'];
    if (taskId == null) return;

    final originalStatus = task['status'];
    setState(() => task['status'] = value ? 'COMPLETED' : 'PENDING');

    try {
      final result = await ApiService.updateTask(
        taskId: taskId.toString(),
        status: value ? 'COMPLETED' : 'PENDING',
      );
      if (result['synced'] == true) {
        await TaskAlarm.onTaskStatusChanged();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => task['status'] = originalStatus); // revert
      _showSnack('Could not update the task. Please try again.', isError: true);
    }
  }

  Future<void> _addTask() async {
    final title = titleController.text.trim();
    if (title.isEmpty) {
      _showSnack('Please give the task a title.', isError: true);
      return;
    }
    if (_companyId == null) {
      _showSnack('Your session is still loading. Try again in a moment.', isError: true);
      return;
    }

    setState(() => _submitting = true);
    try {
      await ApiService.createTask(
        title: title,
        description: subtitleController.text.trim(),
        companyId: _companyId!,
        status: 'PENDING',
        priority: _newPriority,
        assigneeId: _employeeId, // owns the task when we know who "I" am
        dueDate: _dueDate == null
            ? null
            : '${_dueDate!.year.toString().padLeft(4, '0')}-'
                '${_dueDate!.month.toString().padLeft(2, '0')}-'
                '${_dueDate!.day.toString().padLeft(2, '0')}',
      );

      titleController.clear();
      subtitleController.clear();
      _newPriority = 'medium';

      if (mounted) Navigator.pop(context); // close the sheet
      _showSnack('Task created.', isError: false);
      await TaskAlarm.pull(presentIfActive: true);
      await _loadCompanyAndTasks();
    } catch (e) {
      _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showSnack(String msg, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(isError ? Icons.error_outline : Icons.check_circle_outline,
                color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(msg)),
          ],
        ),
        backgroundColor: isError ? AppColors.error : AppColors.success,
      ),
    );
  }

  void _openFocusedTask() {
    final id = widget.focusTaskId;
    if (_openedFocus || id == null || id.isEmpty) return;
    dynamic match;
    for (final task in _tasks) {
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

  void _openDetails(dynamic task) {
    final completed = _isTaskCompleted(task);
    final priority = task['priority']?.toString();
    final assignee = task['assignee'] is Map
        ? '${task['assignee']['firstName'] ?? ''} ${task['assignee']['lastName'] ?? ''}'.trim()
        : (task['assigneeName']?.toString() ?? '');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskDetailsPage(
          title: task['title'] ?? 'No title',
          description: task['description'] ?? 'No description',
          completed: completed,
          priority: priority,
          dueDate: task['dueDate']?.toString() ?? task['deadline']?.toString(),
          assigneeName: assignee.isEmpty ? null : assignee,
          onStatusChanged: (done) => _toggleTaskStatus(task, done),
        ),
      ),
    );
  }

  String _dueLabel(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  Future<void> _pickDueDate(StateSetter setSheet) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null) return;
    setSheet(() => _dueDate = picked);
  }

  void _showAddTaskSheet() {
    _dueDate ??= DateTime.now();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            return Container(
              decoration: const BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('New task',
                      style: TextStyle(
                          color: AppColors.foreground,
                          fontSize: 18,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  const Text('Add a task to your board',
                      style: TextStyle(color: AppColors.mutedForeground, fontSize: 13)),
                  const SizedBox(height: 20),
                  TextField(
                    controller: titleController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'Task title'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: subtitleController,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration:
                        const InputDecoration(hintText: 'Description (optional)'),
                  ),
                  const SizedBox(height: 14),
                  const Text('Priority',
                      style: TextStyle(
                          color: AppColors.mutedForeground,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['low', 'medium', 'high', 'urgent'].map((p) {
                      final selected = _newPriority == p;
                      return ChoiceChip(
                        label: Text(p[0].toUpperCase() + p.substring(1)),
                        selected: selected,
                        onSelected: (_) => setSheet(() => _newPriority = p),
                        showCheckmark: false,
                        backgroundColor: AppColors.muted,
                        selectedColor: AppColors.priorityColor(p).withValues(alpha: 0.14),
                        labelStyle: TextStyle(
                          color: selected
                              ? AppColors.priorityColor(p)
                              : AppColors.mutedForeground,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(
                            color: selected
                                ? AppColors.priorityColor(p).withValues(alpha: 0.4)
                                : AppColors.border,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text('Due date',
                      style: TextStyle(
                          color: AppColors.mutedForeground,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickDueDate(setSheet),
                          icon: const Icon(Icons.alarm_rounded, size: 18),
                          label: Text(
                            _dueDate == null
                                ? 'No reminder'
                                : 'Rings ${_dueLabel(_dueDate!)}',
                          ),
                        ),
                      ),
                      if (_dueDate != null) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () => setSheet(() => _dueDate = null),
                          icon: const Icon(Icons.close_rounded),
                          tooltip: 'No reminder',
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Once it is due, the phone keeps ringing until the task is finished — even if the app is closed.',
                    style: TextStyle(color: AppColors.mutedForeground, fontSize: 12, height: 1.35),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _submitting ? null : _addTask,
                      icon: _submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.add_rounded, size: 20),
                      label: Text(_submitting ? 'Creating…' : 'Create task'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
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
    return Scaffold(
      appBar: AppBar(title: const Text('My Tasks')),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddTaskSheet,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: const Icon(Icons.add_rounded, size: 26),
      ),
      body: RefreshIndicator(
        onRefresh: _loadCompanyAndTasks,
        color: AppColors.primary,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _buildError();
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        _buildProgressCard(),
        const SizedBox(height: 20),
        if (_tasks.isEmpty)
          _buildEmptyState()
        else
          ..._tasks.map(_buildTaskTile),
      ],
    );
  }

  Widget _buildProgressCard() {
    final total = _tasks.length;
    final done = completedTasks;
    final progress = total == 0 ? 0.0 : done / total;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Task progress',
                  style: TextStyle(
                      color: AppColors.foreground,
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
              Text('${(progress * 100).round()}%',
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.muted,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            total == 0 ? 'No tasks yet' : '$done of $total completed',
            style: const TextStyle(
                color: AppColors.mutedForeground,
                fontSize: 13,
                fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskTile(dynamic task) {
    final completed = _isTaskCompleted(task);
    final priority = task['priority']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openDetails(task),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Checkbox(
                  value: completed,
                  onChanged: (v) => _toggleTaskStatus(task, v),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task['title'] ?? 'Untitled task',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: completed
                              ? AppColors.mutedForeground
                              : AppColors.foreground,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          decoration: completed
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (priority != null && priority.isNotEmpty) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: AppColors.priorityColor(priority),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                          ],
                          Expanded(
                            child: Text(
                              (task['description']?.toString().trim().isNotEmpty ?? false)
                                  ? task['description'].toString()
                                  : 'No description',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: AppColors.mutedForeground, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.mutedForeground, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48),
      alignment: Alignment.center,
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.muted,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.check_circle_outline_rounded,
                color: AppColors.mutedForeground, size: 30),
          ),
          const SizedBox(height: 14),
          const Text('All caught up',
              style: TextStyle(
                  color: AppColors.foreground,
                  fontSize: 15,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          const Text('You have no tasks yet. Tap + to add one.',
              style: TextStyle(color: AppColors.mutedForeground, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildError() {
    return ListView(
      // ListView keeps pull-to-refresh working even in the error state.
      padding: const EdgeInsets.symmetric(vertical: 120, horizontal: 32),
      children: [
        const Icon(Icons.cloud_off_rounded, color: AppColors.mutedForeground, size: 40),
        const SizedBox(height: 14),
        Text(
          _error ?? 'Something went wrong.',
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: AppColors.foreground, fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        const Text('Pull down to try again.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.mutedForeground, fontSize: 13)),
        const SizedBox(height: 20),
        Center(
          child: OutlinedButton(
            onPressed: _loadCompanyAndTasks,
            child: const Text('Retry'),
          ),
        ),
      ],
    );
  }
}
