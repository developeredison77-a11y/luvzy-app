import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Finds the name-and-age line over a `ProfileCard` photo. The name and the
/// ", age" are separate texts (only the name is ellipsized), so
/// `find.text('Mira, 26')` no longer matches it.
Finder findProfileTitle(String name, int age, {bool skipOffstage = true}) =>
    find.byWidgetPredicate(
      (w) {
        if (w is! Row || w.children.length < 2) return false;
        final first = w.children[0];
        if (first is! Flexible || first.child is! Text) return false;
        if ((first.child as Text).data != name) return false;
        return find
            .descendant(
              of: find.byWidget(w),
              matching: find.text(', $age', skipOffstage: false),
            )
            .evaluate()
            .isNotEmpty;
      },
      description: 'profile card title "$name, $age"',
      skipOffstage: skipOffstage,
    );
