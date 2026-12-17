import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/widgets/widget_memo.dart';

void main() {
  test('equal inputs return the identical widget and build once', () {
    final memo = WidgetMemo();
    var builds = 0;
    Widget build() {
      builds++;
      return SizedBox(key: ValueKey(builds));
    }

    final first = memo('a', ('input', true), build);
    final second = memo('a', ('input', true), build);

    expect(identical(second, first), isTrue);
    expect(builds, 1);
  });

  test('changed inputs rebuild', () {
    final memo = WidgetMemo();
    var builds = 0;
    Widget build() {
      builds++;
      return SizedBox(key: ValueKey(builds));
    }

    final first = memo('a', ('input', true), build);
    final second = memo('a', ('input', false), build);

    expect(identical(second, first), isFalse);
    expect(builds, 2);

    final third = memo('a', ('input', false), build);
    expect(identical(third, second), isTrue);
    expect(builds, 2);
  });

  test('different keys are kept separate', () {
    final memo = WidgetMemo();
    var builds = 0;
    Widget build() {
      builds++;
      return SizedBox(key: ValueKey(builds));
    }

    final firstA = memo('a', 'input', build);
    final firstB = memo('b', 'input', build);

    expect(identical(firstB, firstA), isFalse);
    expect(builds, 2);
    expect(identical(memo('a', 'input', build), firstA), isTrue);
    expect(identical(memo('b', 'input', build), firstB), isTrue);
    expect(builds, 2);
  });

  test('clear forgets every remembered widget', () {
    final memo = WidgetMemo();
    var builds = 0;
    Widget build() {
      builds++;
      return SizedBox(key: ValueKey(builds));
    }

    final first = memo('a', 'input', build);
    memo.clear();
    final second = memo('a', 'input', build);

    expect(identical(second, first), isFalse);
    expect(builds, 2);
  });

  test('when maxEntries is reached with a new key, the memo starts over', () {
    final memo = WidgetMemo(maxEntries: 2);
    var builds = 0;
    Widget build() {
      builds++;
      return SizedBox(key: ValueKey(builds));
    }

    final firstA = memo('a', 'input', build);
    memo('b', 'input', build);
    final firstC = memo('c', 'input', build);

    expect(builds, 3);
    expect(identical(memo('c', 'input', build), firstC), isTrue);
    expect(builds, 3);

    final secondA = memo('a', 'input', build);
    expect(identical(secondA, firstA), isFalse);
    expect(builds, 4);
  });
}
