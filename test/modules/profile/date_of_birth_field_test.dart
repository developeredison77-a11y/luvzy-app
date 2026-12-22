// The date of birth picker (sign-up and edit profile) opens on 1 January,
// 25 years ago, offers no date younger than 18 years and cannot be typed in.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/widgets/date_of_birth_field.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';

void main() {
  testWidgets(
    'an empty field opens a calendar-only picker on 1 Jan, 25 years ago',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: DateOfBirthField(value: null, onChanged: (_) {}),
          ),
        ),
      );
      await tester.tap(find.byType(DateOfBirthField));
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final dialog = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(dialog.initialDate, DateTime(now.year - 25, 1, 1));
      expect(dialog.lastDate, DateTime(now.year - 18, now.month, now.day));
      expect(dialog.initialEntryMode, DatePickerEntryMode.calendarOnly);
      // No pencil button to switch to typing the date.
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byType(TextField), findsNothing);
    },
  );
}
