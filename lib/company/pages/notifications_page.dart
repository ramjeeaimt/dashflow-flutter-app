import 'package:flutter/material.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:intl/intl.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<dynamic> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiService.getMyNotifications();
      if (!mounted) return;
      setState(() => _items = data);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAllRead() async {
    try {
      await ApiService.markAllNotificationsRead();
    } catch (e) {
      if (mounted) showMessage(context, e.toString(), error: true);
      return;
    }
    if (!mounted) return;
    showMessage(context, 'All marked as read.');
    _load();
  }

  Future<void> _clearAll() async {
    final sure = await confirmAction(
      context,
      title: 'Clear all notifications?',
      message: 'They are removed for good.',
      action: 'Clear all',
      danger: true,
    );
    if (!sure || !mounted) return;
    try {
      await ApiService.clearNotifications();
      if (mounted) showMessage(context, 'Notifications cleared.');
    } catch (e) {
      if (mounted) showMessage(context, e.toString(), error: true);
      return;
    }
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (_items.isNotEmpty) ...[
            AppButton(
              'Mark read',
              kind: AppButtonKind.soft,
              small: true,
              onPressed: _markAllRead,
            ),
            IconButton(
              tooltip: 'Clear all',
              onPressed: _clearAll,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ],
      ),
      body: AppListBody(
        onRefresh: _load,
        loading: _loading,
        error: _error,
        empty: _items.isEmpty
            ? const EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'No notifications yet',
                hint: 'Tasks, leave and company updates appear here.',
              )
            : null,
        slivers: [
          AppSliverGroup(
            count: _items.length,
            builder: (_, i) => _tile(_items[i]),
          ),
        ],
      ),
    );
  }

  Widget _tile(dynamic n) {
    final meta = n['metadata'];
    final type = (meta is Map ? meta['type'] : null)?.toString() ?? '';
    final (icon, color) = _visualFor(type);
    final title = (n['title'] ?? 'Notification').toString();
    final message = (n['message'] ?? '').toString();
    return Padding(
      padding: AppSpace.card,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon, color: color),
          Gap.m,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(title, style: AppText.strong)),
                    Gap.s,
                    Text(
                      _timeAgo(n['createdAt']?.toString()),
                      style: AppText.caption,
                    ),
                  ],
                ),
                // In full: this page is the only place to read it.
                if (message.isNotEmpty) ...[
                  Gap.xs,
                  Text(message, style: AppText.secondary),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  (IconData, Color) _visualFor(String type) {
    final t = type.toUpperCase();
    if (t.contains('TASK')) return (Icons.task_alt_rounded, AppColors.primary);
    if (t.contains('PROJECT')) return (Icons.folder_outlined, AppColors.info);
    if (t.contains('LEAVE')) {
      return (Icons.event_available_outlined, AppColors.warning);
    }
    if (t.contains('ATTEND')) return (Icons.schedule_rounded, AppColors.accent);
    if (t.contains('PAYROLL') || t.contains('PAYMENT')) {
      return (Icons.payments_outlined, AppColors.success);
    }
    return (Icons.notifications_none_rounded, AppColors.primary);
  }

  String _timeAgo(String? iso) {
    final then = DateTime.tryParse(iso ?? '')?.toLocal();
    if (then == null) return '';
    final diff = DateTime.now().difference(then);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return DateFormat('d MMM').format(then);
  }
}
