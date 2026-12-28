import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/navigation/app_route_observer.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_bloc.dart';
import 'package:luvzy_app/modules/calls/call_dock/presentation/bloc/call_dock_bloc.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_bloc.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/domain/services/rtc_engine.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/accept_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/cancel_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/cancel_call_gift_request.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/end_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call_config.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_incoming_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/open_call_permission_settings.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/reject_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/renew_call_token.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_gift_catalog.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/request_call_gift.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/respond_to_call_gift_request.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/report_call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/request_call_permissions.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/send_call_gift.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/send_call_heartbeat.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/start_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_changes.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_state.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/widgets/incoming_call_host.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/start_call.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../helpers/pump_app.dart';
import 'call_fakes.dart';
import 'call_harness.dart';

/// An [ActiveCallBloc] showing a scripted state: it records the events the
/// screen sends (hang-ups are counted, not run) and hands out [rtc]'s
/// coloured stand-in views.
class ScriptedActiveCallBloc extends ActiveCallBloc {
  ScriptedActiveCallBloc(
    CallHarness h,
    ActiveCallState initial, {
    DateTime Function()? now,
  }) : rtc = h.rtc,
       harness = h,
       super(
         getConfig: GetCallConfig(h.repository),
         startCall: StartCall(h.repository),
         acceptCall: AcceptCall(h.repository),
         getCall: GetCall(h.repository),
         cancelCall: CancelCall(h.repository),
         endCall: EndCall(h.repository),
         sendHeartbeat: SendCallHeartbeat(h.repository),
         renewToken: RenewCallToken(h.repository),
         watchChanges: WatchCallChanges(h.repository),
         reportActivity: ReportCallActivity(h.repository),
         requestPermissions: RequestCallPermissions(h.permissions),
         openPermissionSettings: OpenCallPermissionSettings(h.permissions),
         engineFactory: () => h.rtc,
         backgroundService: h.background,
         systemControls: h.systemControls,
         pictureInPicture: h.pip,
         ringback: h.ringback,
         getGiftCatalog: GetGiftCatalog(h.repository),
         sendGift: SendCallGift(h.repository),
         requestGift: RequestCallGift(h.repository),
         respondToGiftRequest: RespondToCallGiftRequest(h.repository),
         cancelGiftRequest: CancelCallGiftRequest(h.repository),
         now: now ?? DateTime.now,
       ) {
    emit(initial);
  }

  final FakeRtc rtc;

  /// The stack behind this bloc (device fakes such as Picture-in-Picture).
  final CallHarness harness;
  final events = <ActiveCallEvent>[];

  /// Shows [state] as if the bloc had emitted it.
  void show(ActiveCallState state) => emit(state);
  int hangUps = 0;

  @override
  RtcEngineGateway? get engine => rtc;

  @override
  void add(ActiveCallEvent event) {
    events.add(event);
    if (event is ActiveCallHangUpRequested) {
      hangUps++;
      return;
    }
    super.add(event);
  }
}

/// An [IncomingCallBloc] that rings on demand.
class ScriptedIncomingCallBloc extends IncomingCallBloc {
  ScriptedIncomingCallBloc(CallHarness h)
    : super(
        getIncomingCall: GetIncomingCall(h.repository),
        rejectCall: RejectCall(h.repository),
        watchChanges: WatchCallChanges(h.repository),
        reportActivity: ReportCallActivity(h.repository),
        getCall: GetCall(h.repository),
        systemUi: h.systemUi,
      );

  void ring(CallRecord call) => emit(IncomingCallRinging(call));
}

/// A call as the live screen tests script it.
CallRecord scriptedCall({
  String type = 'video',
  String direction = 'outgoing',
  bool billable = true,
}) => callRecord({
  'id': 5,
  'type': type,
  'status': 'ongoing',
  'direction': direction,
  'peer': {'id': 9, 'name': 'Ananya', 'age': 24},
  'rate_coins_per_minute': 40,
  'is_billable': billable,
});

const scriptedRtc = RtcCredentials(
  appId: 'agora-app',
  channel: 'lvz_5',
  uid: 12,
  token: 'tok',
);

ActiveCallState scriptedState({
  bool ringing = false,
  String type = 'video',
  String direction = 'outgoing',
  int? remoteUid = 12,
  bool lowBalance = false,
  int? secondsRemaining,
  bool cameraOff = false,
  int elapsed = 7,
  int? talkSecondsRemaining,
  CallTimeWarning timeWarning = CallTimeWarning.none,
  int timeWarningAlert = 0,
}) {
  final call = scriptedCall(type: type, direction: direction);
  return ringing
      ? ActiveCallRinging(
          call: call,
          rtc: scriptedRtc,
          balance: 560,
          remoteUid: remoteUid,
          lowBalance: lowBalance,
          secondsRemaining: secondsRemaining,
          cameraOff: cameraOff,
          elapsedSeconds: elapsed,
          speakerOn: type == 'video',
          talkSecondsRemaining: talkSecondsRemaining,
          timeWarning: timeWarning,
          timeWarningAlert: timeWarningAlert,
        )
      : ActiveCallOngoing(
          call: call,
          rtc: scriptedRtc,
          balance: 560,
          remoteUid: remoteUid,
          lowBalance: lowBalance,
          secondsRemaining: secondsRemaining,
          cameraOff: cameraOff,
          elapsedSeconds: elapsed,
          speakerOn: type == 'video',
          talkSecondsRemaining: talkSecondsRemaining,
          timeWarning: timeWarning,
          timeWarningAlert: timeWarningAlert,
        );
}

Widget _localized({required Widget child, double textScale = 1}) =>
    MediaQuery.withClampedTextScaling(
      minScaleFactor: textScale,
      maxScaleFactor: textScale,
      child: child,
    );

/// Pumps the live call screen over a scripted [state].
Future<ScriptedActiveCallBloc> pumpLive(
  WidgetTester tester,
  ActiveCallState state, {
  Size size = const Size(390, 844),
  double textScale = 1,
  DateTime Function()? now,
  FakeRtc? rtc,
  Widget page = const LiveCallPage(),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final h = CallHarness(rtcEngine: rtc);
  final bloc = ScriptedActiveCallBloc(h, state, now: now);
  final summary = callSummaryBlocFor(h.repository);
  addTearDown(() {
    bloc.close();
    summary.close();
    h.dispose();
  });
  await tester.pumpWidget(
    RepositoryProvider<MediaAuth>.value(
      value: testMediaAuth(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ActiveCallBloc>.value(value: bloc),
          BlocProvider<CallSummaryBloc>.value(value: summary),
          BlocProvider<CallPipBloc>.value(value: h.pipBloc),
          BlocProvider<CallDockBloc>.value(value: h.dockBloc),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => _localized(
            textScale: textScale,
            child: child ?? const SizedBox.shrink(),
          ),
          home: page,
        ),
      ),
    ),
  );
  await tester.pump();
  return bloc;
}

/// The whole app around the calls module: router with a home page, the live
/// call route and a wallet stand-in, the app-scoped call blocs and the
/// `IncomingCallHost` wrapper.
class CallRig {
  CallRig({
    GatedHttpAdapter? api,
    String role = 'boy',
    FakeRtc? rtc,
    bool withTile = false,
    this.tileRequest = const StartCallRequest.random(),
    List<RouteBase> extraRoutes = const [],
    ActiveCallBloc Function(CallHarness h)? activeCall,
  }) : h = CallHarness(adapter: api, role: role, rtcEngine: rtc) {
    _custom = activeCall?.call(h);
    router = GoRouter(
      navigatorKey: navigatorKey,
      initialLocation: '/home',
      observers: [appRouteObserver],
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => Scaffold(
            body: withTile
                ? ValueListenableBuilder<bool>(
                    valueListenable: showTile,
                    builder: (context, show, _) => show
                        ? CallTile(request: tileRequest)
                        : const Text('tile gone'),
                  )
                : const Text('home'),
          ),
        ),
        GoRoute(
          path: AppRoutes.liveCall,
          builder: (context, state) => BlocProvider<CallSummaryBloc>.value(
            value: summary,
            child: const LiveCallPage(),
          ),
        ),
        GoRoute(
          path: AppRoutes.wallet,
          builder: (context, state) => const Text('wallet page'),
        ),
        ...extraRoutes,
      ],
    );
  }

  final CallHarness h;
  late final CallSummaryBloc summary = callSummaryBlocFor(h.repository);
  final StartCallRequest tileRequest;
  final navigatorKey = GlobalKey<NavigatorState>();
  late final GoRouter router;
  final showTile = ValueNotifier<bool>(true);

  GatedHttpAdapter get api => h.api;
  FakeRtc get rtc => h.rtc;
  ActiveCallBloc? _custom;
  ActiveCallBloc get bloc => _custom ?? h.bloc;
  IncomingCallBloc get incoming => h.incoming;

  Future<void> pump(WidgetTester tester, {double textScale = 1}) async {
    await tester.pumpWidget(
      RepositoryProvider<MediaAuth>.value(
        value: testMediaAuth(),
        child: MultiBlocProvider(
          providers: [
            BlocProvider<ActiveCallBloc>.value(value: bloc),
            BlocProvider<IncomingCallBloc>.value(value: h.incoming),
            BlocProvider<CallPipBloc>.value(value: h.pipBloc),
            BlocProvider<CallDockBloc>.value(value: h.dockBloc),
            BlocProvider<AppStatusBloc>.value(value: h.statusBloc),
          ],
          child: MaterialApp.router(
            theme: AppTheme.dark,
            locale: const Locale('en'),
            supportedLocales: const [Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            routerConfig: router,
            builder: (context, child) => _localized(
              textScale: textScale,
              child: IncomingCallHost(
                router: router,
                navigatorKey: navigatorKey,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(tick);
  }

  Future<void> tearDown(WidgetTester tester) async {
    AppToast.dismiss();
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(_custom?.close());
    await h.close(tester);
    unawaited(summary.close());
    router.dispose();
    showTile.dispose();
  }
}

/// A launching widget that may go away while its call is placed.
class CallTile extends StatelessWidget {
  const CallTile({required this.request, super.key});

  final StartCallRequest request;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => startCall(context, request),
    child: const Text('Place call'),
  );
}
