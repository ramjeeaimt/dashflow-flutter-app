import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/requests/request_list.dart';
import 'package:dashflow/features/requests/staff_request.dart';
import 'package:dashflow/features/wfh/pages/new_wfh_screen.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// The user's own requests to work from home.
class WfhScreen extends StatefulWidget {
  const WfhScreen({super.key});

  @override
  State<WfhScreen> createState() => _WfhScreenState();
}

class _WfhScreenState extends State<WfhScreen> {
  final _list = GlobalKey<RequestListState>();

  Future<List<StaffRequest>> _load() async {
    final session = await UserSession.load();
    if (session == null) throw const ApiException('Please sign in again.');
    return StaffRequest.parse(
      await ApiService.getWorkFromHomeRequests(session.id),
      leave: false,
    );
  }

  Future<void> _ask() async {
    final sent = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NewWfhScreen()),
    );
    if (sent == true) _list.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Work from home'),
      actions: [
        AppButton(
          'Ask',
          icon: Icons.add_rounded,
          kind: AppButtonKind.soft,
          small: true,
          onPressed: _ask,
        ),
      ],
    ),
    body: RequestList(
      key: _list,
      load: _load,
      empty: const EmptyState(
        icon: Icons.home_work_outlined,
        title: 'No requests yet',
        hint: 'Tap Ask to work from home on some days.',
      ),
    ),
  );
}
