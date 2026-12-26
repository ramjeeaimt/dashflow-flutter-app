import 'package:dashflow/shared/ui/app_bottom_bar.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Pages behind the bottom bar. Back goes to the first tab, and from there
/// asks before leaving the app.
class TabShell extends StatefulWidget {
  final List<AppTab> tabs;

  /// Builds the page of the open tab. The second value opens another tab.
  final Widget Function(int current, ValueChanged<int> open) builder;
  const TabShell({super.key, required this.tabs, required this.builder});

  @override
  State<TabShell> createState() => _TabShellState();
}

class _TabShellState extends State<TabShell> {
  int _current = 0;

  void _open(int tab) => setState(() => _current = tab);

  Future<void> _onBackPressed() async {
    if (_current != 0) return _open(0);
    final leave = await confirmAction(
      context,
      title: 'Exit Dashflow?',
      message: 'You will stay signed in.',
      action: 'Exit',
      cancel: 'Stay',
    );
    if (leave && mounted) SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _onBackPressed();
    },
    child: Scaffold(
      body: widget.builder(_current, _open),
      bottomNavigationBar: AppBottomBar(
        tabs: widget.tabs,
        current: _current,
        onChanged: _open,
      ),
    ),
  );
}
