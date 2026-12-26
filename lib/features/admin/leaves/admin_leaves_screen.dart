import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/requests/request_list.dart';
import 'package:dashflow/features/requests/staff_request.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Everyone's leave and work-from-home requests, to approve or decline.
class AdminLeavesScreen extends StatefulWidget {
  const AdminLeavesScreen({super.key});

  @override
  State<AdminLeavesScreen> createState() => _AdminLeavesScreenState();
}

class _AdminLeavesScreenState extends State<AdminLeavesScreen> {
  bool _leave = true;

  static Future<List<StaffRequest>> _loadLeaves() async =>
      StaffRequest.parse(await ApiService.getTeamLeaves(), leave: true);

  static Future<List<StaffRequest>> _loadFromHome() async {
    final session = await UserSession.load();
    return StaffRequest.parse(
      await ApiService.getTeamWorkFromHomeRequests(session?.companyId),
      leave: false,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Requests')),
    body: Column(
      children: [
        Padding(
          padding: AppSpace.pageTop,
          child: Segmented<bool>(
            options: const {true: 'Leave', false: 'Work from home'},
            selected: _leave,
            onChanged: (v) => setState(() => _leave = v),
          ),
        ),
        Expanded(
          child: RequestList(
            key: ValueKey(_leave),
            team: true,
            load: _leave ? _loadLeaves : _loadFromHome,
            empty: const EmptyState(
              icon: Icons.inbox_outlined,
              title: 'No requests yet',
            ),
          ),
        ),
      ],
    ),
  );
}
