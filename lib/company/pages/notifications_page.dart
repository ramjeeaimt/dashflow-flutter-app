import 'package:flutter/material.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/theme/app_colors.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<dynamic> _items = [];
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final data = await ApiService.getMyNotifications();
      if (!mounted) return;
      setState(() => _items = data);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAllRead() async {
    try {
      await ApiService.markAllNotificationsRead();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Marked all as read')),
      );
      _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not mark notifications read')),
      );
    }
  }

  Future<void> _clearAll() async {
    try {
      await ApiService.clearNotifications();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notifications cleared')),
      );
      _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not clear notifications')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (_items.isNotEmpty) ...[
            IconButton(
              tooltip: 'Mark all read',
              icon: const Icon(Icons.done_all_rounded),
              onPressed: _markAllRead,
            ),
            IconButton(
              tooltip: 'Clear all',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _clearAll,
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.primary,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error) {
      return _message(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load notifications',
        hint: 'Pull down to try again.',
      );
    }
    if (_items.isEmpty) {
      return _message(
        icon: Icons.notifications_none_rounded,
        title: 'No notifications yet',
        hint: "You'll see task assignments and updates here.",
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) => _tile(_items[i]),
    );
  }

  Widget _tile(dynamic n) {
    final meta = n['metadata'];
    final type = (meta is Map ? meta['type'] : null)?.toString() ?? '';
    final visual = _visualFor(type);
    final title = (n['title'] ?? 'Notification').toString();
    final message = (n['message'] ?? '').toString();
    final time = _timeAgo(n['createdAt']?.toString());

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: visual.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(visual.icon, color: visual.color, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.foreground,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (time.isNotEmpty)
                      Text(time,
                          style: const TextStyle(
                              color: AppColors.mutedForeground, fontSize: 11.5)),
                  ],
                ),
                if (message.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    message,
                    style: const TextStyle(
                        color: AppColors.mutedForeground, fontSize: 13, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _message({required IconData icon, required String title, required String hint}) {
    return ListView(
      // ListView so pull-to-refresh works in empty/error states too.
      padding: const EdgeInsets.symmetric(vertical: 130, horizontal: 32),
      children: [
        Icon(icon, size: 42, color: AppColors.mutedForeground),
        const SizedBox(height: 14),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: AppColors.foreground, fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(hint,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.mutedForeground, fontSize: 13)),
      ],
    );
  }

  _Visual _visualFor(String type) {
    final t = type.toUpperCase();
    if (t.contains('TASK')) return _Visual(Icons.check_circle_outline_rounded, AppColors.primary);
    if (t.contains('PROJECT')) return _Visual(Icons.folder_outlined, AppColors.primary);
    if (t.contains('LEAVE')) return _Visual(Icons.event_busy_rounded, AppColors.warning);
    if (t.contains('ATTEND')) return _Visual(Icons.access_time_rounded, AppColors.warning);
    if (t.contains('PAYROLL') || t.contains('PAYMENT')) {
      return _Visual(Icons.payments_outlined, AppColors.success);
    }
    return _Visual(Icons.notifications_none_rounded, AppColors.secondary);
  }

  String _timeAgo(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final then = DateTime.tryParse(iso);
    if (then == null) return '';
    final diff = DateTime.now().difference(then.toLocal());
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    final d = then.toLocal();
    const m = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${m[d.month]} ${d.day}';
  }
}

class _Visual {
  final IconData icon;
  final Color color;
  _Visual(this.icon, this.color);
}
