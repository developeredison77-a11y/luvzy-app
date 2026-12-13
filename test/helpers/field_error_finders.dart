import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The `errorText` of the [InputDecorator] inside (or around) [field]: null
/// means the field shows no message and no error border.
String? fieldErrorText(WidgetTester tester, Finder field) {
  final inside = find.descendant(
    of: field,
    matching: find.byType(InputDecorator),
  );
  final decorator = inside.evaluate().isNotEmpty
      ? inside.first
      : find.ancestor(of: field, matching: find.byType(InputDecorator)).first;
  return tester.widget<InputDecorator>(decorator).decoration.errorText;
}
