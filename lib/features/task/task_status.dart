import 'package:dashflow/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// The four steps a task goes through on the server.
enum TaskStatus {
  todo('todo', 'To do', AppColors.primary),
  inProgress('in-progress', 'In progress', AppColors.warning),
  review('review', 'Review', AppColors.accent),
  done('done', 'Finished', AppColors.success);

  /// How the server writes it.
  final String key;
  final String label;
  final Color color;
  const TaskStatus(this.key, this.label, this.color);

  static TaskStatus of(dynamic task) =>
      switch ('${task['status']}'.toLowerCase()) {
        'done' || 'completed' || 'complete' => done,
        'in-progress' || 'in_progress' => inProgress,
        'review' => review,
        _ => todo,
      };
}

/// Whether [task] is assigned to the person with this user id.
bool isTaskOf(String userId, dynamic task) {
  if (task is! Map) return false;
  final assignee = task['assignee'];
  return task['isMine'] == true ||
      (assignee is Map && assignee['userId']?.toString() == userId);
}
