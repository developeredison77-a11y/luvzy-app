import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/lifecycle/call_block.dart';
import 'package:luvzy_app/modules/developer_options/domain/usecases/close_app.dart';
import 'package:luvzy_app/modules/developer_options/domain/usecases/get_developer_options_enabled.dart';
import 'package:luvzy_app/modules/developer_options/domain/usecases/open_developer_options_settings.dart';
import 'package:luvzy_app/modules/developer_options/domain/usecases/watch_developer_options.dart';
import 'package:luvzy_app/modules/developer_options/presentation/bloc/developer_options_bloc.dart';
import 'package:luvzy_app/modules/developer_options/presentation/bloc/developer_options_event.dart';
import 'package:luvzy_app/modules/developer_options/presentation/bloc/developer_options_state.dart';

import '../../fakes/developer_options/fake_developer_options_repository.dart';

void main() {
  late FakeDeveloperOptionsRepository repository;
  late StreamController<bool> foreground;
  late StreamController<void> resumes;
  late StreamController<bool> calls;
  late CallBlock callBlock;
  late bool callInProgress;
  late int ended;
  late DeveloperOptionsBloc bloc;

  DeveloperOptionsBloc build({bool enforced = true}) => DeveloperOptionsBloc(
    getEnabled: GetDeveloperOptionsEnabled(repository),
    openSettings: OpenDeveloperOptionsSettings(repository),
    closeApp: CloseApp(repository),
    watchChanges: WatchDeveloperOptions(repository),
    callBlock: callBlock,
    foreground: foreground.stream,
    resumes: resumes.stream,
    enforced: enforced,
    callInProgress: () => callInProgress,
    callActivity: calls.stream,
    endCalls: () => ended++,
  );

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    repository = FakeDeveloperOptionsRepository();
    foreground = StreamController<bool>.broadcast();
    calls = StreamController<bool>.broadcast();
    resumes = StreamController<void>.broadcast();
    callBlock = CallBlock();
    callInProgress = false;
    ended = 0;
  });

  tearDown(() async {
    await bloc.close();
    await foreground.close();
    await calls.close();
    await resumes.close();
    await repository.changes.close();
  });

  test('not enforced: allowed, the platform is never asked', () async {
    bloc = build(enforced: false);
    expect(bloc.state, const DeveloperOptionsAllowed());
    repository.enabled = true;
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    foreground.add(true);
    await settle();
    expect(bloc.state, const DeveloperOptionsAllowed());
    expect(repository.checks, 0);
  });

  test('starts checking, then allowed when the switch is off', () async {
    bloc = build();
    expect(bloc.state, const DeveloperOptionsChecking());
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    expect(bloc.state, const DeveloperOptionsAllowed());
  });

  test('blocked when the switch is on', () async {
    repository.enabled = true;
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    expect(bloc.state, const DeveloperOptionsBlocked());
    expect(bloc.state.blocked, isTrue);
  });

  test('resume rechecks: unblocks after the switch is turned off', () async {
    repository.enabled = true;
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    expect(bloc.state, const DeveloperOptionsBlocked());

    foreground.add(true);
    await settle();
    expect(bloc.state, const DeveloperOptionsBlocked());
    expect(repository.checks, 2);

    repository.enabled = false;
    foreground.add(false);
    foreground.add(true);
    await settle();
    expect(bloc.state, const DeveloperOptionsAllowed());
    expect(repository.checks, 3);
  });

  test('resume blocks when the switch was turned on meanwhile', () async {
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    repository.enabled = true;
    foreground.add(true);
    await settle();
    expect(bloc.state, const DeveloperOptionsBlocked());
  });

  test('blocking with a call in progress ends the call once', () async {
    repository.enabled = true;
    callInProgress = true;
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    expect(ended, 1);

    foreground.add(true);
    await settle();
    expect(ended, 1);
  });

  test('blocking without a call ends nothing', () async {
    repository.enabled = true;
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    expect(ended, 0);
  });

  test('a call starting while blocked is ended', () async {
    repository.enabled = true;
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();

    callInProgress = true;
    calls.add(true);
    await settle();
    expect(ended, 1);

    callInProgress = false;
    calls.add(false);
    await settle();
    expect(ended, 1);
  });

  test('a call starting while allowed is left alone', () async {
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    callInProgress = true;
    calls.add(true);
    await settle();
    expect(ended, 0);
  });

  test('a failed first check counts as allowed', () async {
    repository.error = StateError('no platform');
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    expect(bloc.state, const DeveloperOptionsAllowed());
  });

  test('a failed later check keeps the last state', () async {
    repository.enabled = true;
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    expect(bloc.state, const DeveloperOptionsBlocked());

    repository.error = StateError('no platform');
    foreground.add(true);
    await settle();
    expect(bloc.state, const DeveloperOptionsBlocked());
  });

  test('Open Settings and Close App taps call the use cases', () async {
    repository.enabled = true;
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();

    bloc.add(const DeveloperOptionsOpenSettingsTapped());
    await settle();
    expect(repository.opened, 1);
    expect(repository.closed, 0);

    bloc.add(const DeveloperOptionsCloseAppTapped());
    await settle();
    expect(repository.closed, 1);
    expect(bloc.state, const DeveloperOptionsBlocked());
  });

  test('not enforced: call events never end a call', () async {
    repository.enabled = true;
    callInProgress = true;
    bloc = build(enforced: false);
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    calls.add(true);
    await settle();
    expect(ended, 0);
    expect(repository.checks, 0);
  });

  test(
    'call activity while blocked but no call really live ends nothing',
    () async {
      repository.enabled = true;
      bloc = build();
      bloc.add(const DeveloperOptionsStarted());
      await settle();
      calls.add(true);
      await settle();
      expect(ended, 0);
    },
  );

  test(
    'unblocked then blocked again with a call ends the call again',
    () async {
      repository.enabled = true;
      callInProgress = true;
      bloc = build();
      bloc.add(const DeveloperOptionsStarted());
      await settle();
      expect(ended, 1);

      repository.enabled = false;
      foreground.add(true);
      await settle();
      expect(bloc.state, const DeveloperOptionsAllowed());

      repository.enabled = true;
      foreground.add(true);
      await settle();
      expect(bloc.state, const DeveloperOptionsBlocked());
      expect(ended, 2);
    },
  );

  test(
    'a failed check while blocked keeps blocked and ends nothing more',
    () async {
      repository.enabled = true;
      callInProgress = true;
      bloc = build();
      bloc.add(const DeveloperOptionsStarted());
      await settle();
      repository.error = StateError('boom');
      foreground.add(true);
      await settle();
      expect(bloc.state, const DeveloperOptionsBlocked());
      expect(ended, 1);
    },
  );

  test('foreground=false does not trigger a check', () async {
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    final before = repository.checks;
    foreground.add(false);
    await settle();
    expect(repository.checks, before);
  });

  test('resume without a foreground flip (PiP, then expand) blocks', () async {
    callInProgress = true;
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    expect(bloc.state, const DeveloperOptionsAllowed());
    expect(ended, 0);

    repository.enabled = true;
    resumes.add(null);
    await settle();
    expect(bloc.state, const DeveloperOptionsBlocked());
    expect(ended, 1);
  });

  test('a change event to on while allowed blocks and ends the call', () async {
    callInProgress = true;
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();

    repository.changes.add(true);
    await settle();
    expect(bloc.state, const DeveloperOptionsBlocked());
    expect(ended, 1);
    expect(repository.checks, 1, reason: 'the event carries the value');
  });

  test('a change event to off while blocked unblocks', () async {
    repository.enabled = true;
    bloc = build();
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    expect(bloc.state, const DeveloperOptionsBlocked());

    repository.changes.add(false);
    await settle();
    expect(bloc.state, const DeveloperOptionsAllowed());
  });

  test('not enforced: change events are ignored', () async {
    bloc = build(enforced: false);
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    repository.changes.add(true);
    await settle();
    expect(bloc.state, const DeveloperOptionsAllowed());
    expect(callBlock.blocked, isFalse);
  });

  test('CallBlock follows the state', () async {
    repository.enabled = true;
    bloc = build();
    expect(callBlock.blocked, isFalse);
    bloc.add(const DeveloperOptionsStarted());
    await settle();
    expect(callBlock.blocked, isTrue);

    repository.changes.add(false);
    await settle();
    expect(callBlock.blocked, isFalse);

    repository.changes.add(true);
    await settle();
    expect(callBlock.blocked, isTrue);
  });
}
