import 'package:dashflow/features/requests/request_sheet.dart';
import 'package:dashflow/features/requests/staff_request.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Requests by month, with the number in each status on top as a filter.
class RequestList extends StatefulWidget {
  final Future<List<StaffRequest>> Function() load;

  /// The requests of everyone, to decide on, instead of one's own.
  final bool team;
  final EmptyState empty;

  const RequestList({
    super.key,
    required this.load,
    required this.empty,
    this.team = false,
  });

  @override
  State<RequestList> createState() => RequestListState();
}

class RequestListState extends State<RequestList> {
  List<StaffRequest> _all = [];
  RequestStatus? _filter;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await widget.load();
      if (mounted) setState(() => _all = all);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(StaffRequest request) async {
    final changed = await showRequest(context, request, team: widget.team);
    if (changed && mounted) reload();
  }

  String _count(RequestStatus status) =>
      '${_all.where((r) => r.status == status).length}';

  @override
  Widget build(BuildContext context) {
    final filter = _filter;
    final shown = [
      for (final r in _all)
        if (filter == null || r.status == filter) r,
    ];
    final months = <String, List<StaffRequest>>{};
    for (final request in shown) {
      final month = DateFormat('MMMM yyyy').format(request.start);
      (months[month] ??= []).add(request);
    }
    const filters = [null, ...RequestStatus.values];

    return AppListBody(
      onRefresh: reload,
      loading: _loading,
      error: _error,
      empty: _all.isEmpty ? widget.empty : null,
      slivers: [
        SliverToBoxAdapter(
          child: StatStrip(
            [
              ('${_all.length}', 'All', AppColors.primary),
              for (final s in RequestStatus.values)
                (_count(s), s.label, s.color),
            ],
            selected: filters.indexOf(filter),
            onTap: (i) => setState(() => _filter = filters[i]),
          ),
        ),
        if (shown.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.event_available_outlined,
              title: 'No ${filter?.label.toLowerCase()} requests',
            ),
          ),
        for (final MapEntry(key: month, value: requests) in months.entries) ...[
          SliverToBoxAdapter(child: SectionHeader(month)),
          AppSliverGroup(
            count: requests.length,
            builder: (_, i) => RequestRow(
              requests[i],
              team: widget.team,
              onTap: () => _open(requests[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class RequestRow extends StatelessWidget {
  final StaffRequest request;
  final bool team;
  final VoidCallback onTap;
  const RequestRow(
    this.request, {
    super.key,
    required this.onTap,
    this.team = false,
  });

  @override
  Widget build(BuildContext context) {
    final status = request.status;
    return AppRow(
      leading: team
          ? Avatar(request.person)
          : IconTile(request.icon, color: status.color),
      title: team ? request.person : request.dates,
      subtitle: team
          ? '${request.shortDates} · ${request.type}'
          : '${request.type} · ${request.duration}',
      trailing: Pill(status.label, status.color),
      onTap: onTap,
    );
  }
}
