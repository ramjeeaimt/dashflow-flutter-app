import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Something to choose in [pickOne].
typedef AppOption = ({String id, String title, String subtitle});

/// Lets the user choose from a list that comes from the server. Null when the
/// sheet was closed without a choice.
Future<AppOption?> pickOne(
  BuildContext context, {
  required String title,
  required Future<List<AppOption>> Function() load,
}) => showAppSheet<AppOption>(
  context,
  (_) => _PickerSheet(title: title, load: load),
);

class _PickerSheet extends StatefulWidget {
  final String title;
  final Future<List<AppOption>> Function() load;
  const _PickerSheet({required this.title, required this.load});

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  late Future<List<AppOption>> _options = widget.load();
  String _search = '';

  @override
  Widget build(BuildContext context) => AppSheet(
    title: widget.title,
    children: [
      FutureBuilder(
        future: _options,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: AppLoader());
          }
          if (snapshot.hasError) {
            return EmptyState.error(
              '${snapshot.error}',
              onRetry: () => setState(() => _options = widget.load()),
            );
          }
          final search = _search.trim().toLowerCase();
          final shown = [
            for (final option in snapshot.data!)
              if (option.title.toLowerCase().contains(search)) option,
          ];
          return Column(
            children: [
              SearchField(
                hint: 'Search',
                onChanged: (v) => setState(() => _search = v),
              ),
              Gap.m,
              if (shown.isEmpty)
                const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Nothing found',
                )
              else
                AppGroup(
                  children: [
                    for (final option in shown)
                      AppRow(
                        leading: Avatar(option.title),
                        title: option.title,
                        subtitle: option.subtitle,
                        onTap: () => Navigator.pop(context, option),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    ],
  );
}
