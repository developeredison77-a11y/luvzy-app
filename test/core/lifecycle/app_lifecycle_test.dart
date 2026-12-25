import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';

void main() {
  test('resumed and inactive are foreground; the rest is background', () {
    final lifecycle = AppLifecycle();
    final seen = <bool>[];
    lifecycle.changes.listen(seen.add);
    expect(lifecycle.isForeground, isTrue);

    lifecycle.didChangeAppLifecycleState(AppLifecycleState.inactive);
    expect(lifecycle.isForeground, isTrue, reason: 'shade / switcher');
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.hidden);
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(lifecycle.isForeground, isFalse);
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.detached);
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(lifecycle.isForeground, isTrue);
    lifecycle.dispose();
  });

  test('only real changes are announced', () async {
    final lifecycle = AppLifecycle();
    final seen = <bool>[];
    lifecycle.changes.listen(seen.add);
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.hidden);
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    expect(seen, [false, true]);
    lifecycle.dispose();
  });

  test('start observes the binding once and dispose stops it', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final lifecycle = AppLifecycle()
      ..start()
      ..start();
    final seen = <bool>[];
    lifecycle.changes.listen(seen.add);
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.paused,
    );
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await Future<void>.delayed(Duration.zero);
    expect(seen, [false, true], reason: 'one observer, one event each');
    lifecycle.dispose();
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.paused,
    );
    expect(lifecycle.isForeground, isTrue);
  });

  test('resumes fires on paused->resumed and inactive->resumed only', () async {
    final lifecycle = AppLifecycle();
    var resumes = 0;
    final changes = <bool>[];
    lifecycle.resumes.listen((_) => resumes++);
    lifecycle.changes.listen(changes.add);

    lifecycle.didChangeAppLifecycleState(AppLifecycleState.inactive);
    await Future<void>.delayed(Duration.zero);
    expect(resumes, 0, reason: 'resumed -> inactive is not a resume');

    lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    expect(resumes, 1, reason: 'inactive -> resumed');
    expect(changes, isEmpty, reason: 'both are foreground: no change event');

    lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
    await Future<void>.delayed(Duration.zero);
    expect(resumes, 1, reason: 'paused is not a resume');

    lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    expect(resumes, 2, reason: 'paused -> resumed');
    expect(changes, [false, true]);
    lifecycle.dispose();
  });

  test('resumes stays quiet after dispose', () async {
    final lifecycle = AppLifecycle();
    var resumes = 0;
    lifecycle.resumes.listen((_) => resumes++);
    lifecycle.dispose();
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    expect(resumes, 0);
  });
}
