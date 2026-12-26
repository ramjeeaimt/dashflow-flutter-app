import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Screens take colours, sizes, text styles, buttons and cards from
/// `core/theme` and `shared/ui`. This finds a screen that writes its own.
void main() {
  // Old widgets that nothing in the app uses.
  const unused = [
    'lib/core/archive/widgets/',
    'lib/shared/components/custom_input_field.dart',
  ];
  const notScreens = ['lib/core/theme/', 'lib/shared/ui/'];
  final ownStyle = RegExp(
    r'\bColor\(0x|\bColors\.|\bTextStyle\(|fontSize:|BorderRadius\.|'
    r'\b(?:Elevated|Outlined|Filled|FloatingAction)Button\b|\bstyleFrom\(|'
    r'\bCard\(|SizedBox\((?:height|width): \d+\)|'
    r'EdgeInsets\.\w+\([^)]*\d',
  );

  test('no screen has its own colours, sizes or buttons', () {
    final found = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      final path = file.path.replaceAll(r'\', '/');
      if (file is! File ||
          !path.endsWith('.dart') ||
          notScreens.any(path.startsWith) ||
          unused.any(path.startsWith)) {
        continue;
      }
      for (final (i, line) in file.readAsLinesSync().indexed) {
        if (ownStyle.hasMatch(line)) found.add('$path:${i + 1} $line');
      }
    }
    expect(found, isEmpty, reason: found.join('\n'));
  });
}
