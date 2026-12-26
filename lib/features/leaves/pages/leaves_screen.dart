import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/leaves/pages/new_leave_screen.dart';
import 'package:dashflow/features/requests/request_list.dart';
import 'package:dashflow/features/requests/staff_request.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

class LeaveScreen extends StatefulWidget {
  const LeaveScreen({super.key});

  @override
  State<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends State<LeaveScreen> {
  final _list = GlobalKey<RequestListState>();

  Future<List<StaffRequest>> _load() async {
    final session = await UserSession.load();
    if (session == null) throw const ApiException('Please sign in again.');
    return StaffRequest.parse(
      await ApiService.getLeaveHistory(session.id),
      leave: true,
    );
  }

  Future<void> _apply() async {
    final sent = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NewLeaveScreen()),
    );
    if (sent == true) _list.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Leave'),
      actions: [
        AppButton(
          'Apply',
          icon: Icons.add_rounded,
          kind: AppButtonKind.soft,
          small: true,
          onPressed: _apply,
        ),
      ],
    ),
    body: RequestList(
      key: _list,
      load: _load,
      empty: const EmptyState(
        icon: Icons.event_available_outlined,
        title: 'No leave requests yet',
        hint: 'Tap Apply to ask for leave.',
      ),
    ),
  );
}
