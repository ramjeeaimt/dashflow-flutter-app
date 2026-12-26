import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/requests/staff_request.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Shows a request with what can be done about it: HR decides on [team]
/// requests, everyone else can withdraw their own. True when it changed.
Future<bool> showRequest(
  BuildContext context,
  StaffRequest request, {
  bool team = false,
}) async =>
    await showAppSheet<bool>(
      context,
      (_) => _RequestSheet(request: request, team: team),
    ) ??
    false;

class _RequestSheet extends StatefulWidget {
  final StaffRequest request;
  final bool team;
  const _RequestSheet({required this.request, required this.team});

  @override
  State<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends State<_RequestSheet> {
  final _comment = TextEditingController();
  bool _busy = false;
  String? _error;

  StaffRequest get request => widget.request;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send(Future<void> Function() call, String done) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await call();
      if (!mounted) return;
      showMessage(context, done);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _decide(bool approve) async {
    if (!approve) {
      final sure = await confirmAction(
        context,
        title: 'Decline this request?',
        message: request.isLeave
            ? 'If ${request.person} is absent on these days anyway, payroll '
                  'takes off two days of pay for each of them.'
            : '${request.person} will have to work from the office.',
        action: 'Decline',
        danger: true,
      );
      if (!sure || !mounted) return;
    }
    final decide = request.isLeave
        ? ApiService.decideLeave
        : ApiService.decideWorkFromHome;
    await _send(
      () => decide(request.id, approve: approve, comment: _comment.text),
      approve ? 'Request approved.' : 'Request declined.',
    );
  }

  Future<void> _withdraw() async {
    final sure = await confirmAction(
      context,
      title: 'Withdraw this request?',
      message: '${request.type}, ${request.dates}',
      action: 'Withdraw',
      cancel: 'Keep',
      danger: true,
    );
    if (!sure || !mounted) return;
    await _send(
      () => request.isLeave
          ? ApiService.withdrawLeave(request.id)
          : ApiService.withdrawWorkFromHome(request.id),
      'Request withdrawn.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = request.status;
    final pending = status == RequestStatus.pending;
    final team = widget.team;
    return AppSheet(
      title: team ? request.person : request.type,
      subtitle: team ? request.type : request.dates,
      badge: Pill(status.label, status.color),
      children: [
        const Divider(),
        Gap.s,
        if (team) AppField('Dates', request.dates),
        AppField('Duration', request.duration),
        if (request.managerStatus.isNotEmpty)
          AppField('Manager', UserSession.titleCase(request.managerStatus)),
        Gap.s,
        TextBox(
          'Reason',
          request.reason.isEmpty ? 'Not given' : request.reason,
        ),
        if (request.comment.isNotEmpty) ...[
          Gap.m,
          TextBox('HR comment', request.comment),
        ],
        if (pending && team) ...[
          Gap.m,
          TextField(
            controller: _comment,
            maxLength: 300,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Comment (optional)'),
          ),
        ],
        if (_error != null) ...[Gap.m, InlineNote(_error!)],
        if (pending) ...[
          Gap.l,
          if (team)
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    'Decline',
                    kind: AppButtonKind.dangerSoft,
                    onPressed: _busy ? null : () => _decide(false),
                  ),
                ),
                Gap.m,
                Expanded(
                  child: AppButton(
                    'Approve',
                    busy: _busy,
                    onPressed: () => _decide(true),
                  ),
                ),
              ],
            )
          else
            AppButton(
              'Withdraw request',
              kind: AppButtonKind.dangerSoft,
              busy: _busy,
              onPressed: _withdraw,
            ),
        ],
      ],
    );
  }
}
