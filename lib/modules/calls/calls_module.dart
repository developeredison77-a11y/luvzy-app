import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/composition/session_hooks.dart';
import '../../core/lifecycle/app_lifecycle.dart';
import '../../core/realtime/realtime_hub.dart';
import '../../core/navigation/app_navigator.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/push/push_registrar.dart';
import '../../injection_container.dart';
import '../app_status/gate/presentation/bloc/app_status_bloc.dart';
import '../app_status/gate/presentation/bloc/app_status_state.dart';
import '../wallet/domain/services/play_billing_flags.dart';
import '../wallet/purchase/presentation/bloc/purchase_bloc.dart';
import 'call_alerts/presentation/bloc/call_alerts_bloc.dart';
import 'call_alerts/presentation/bloc/call_alerts_event.dart';
import 'call_summary/presentation/bloc/call_summary_bloc.dart';
import 'calls/presentation/bloc/calls_bloc.dart';
import 'calls/presentation/bloc/calls_event.dart';
import 'calls/presentation/pages/calls_page.dart';
import 'data/datasources/call_remote_data_source.dart';
import 'data/repositories/call_repository_impl.dart';
import 'data/services/agora_rtc_engine_gateway.dart';
import 'data/services/method_channel_call_background_service.dart';
import 'data/services/method_channel_call_keyguard.dart';
import 'data/services/method_channel_call_picture_in_picture.dart';
import 'data/services/method_channel_call_ringback.dart';
import 'data/services/method_channel_incoming_call_system_ui.dart';
import 'data/services/method_channel_ongoing_call_controls.dart';
import 'data/services/plugin_call_alerts_permission.dart';
import 'data/services/plugin_call_permissions.dart';
import 'data/services/secure_call_alerts_preferences.dart';
import 'domain/entities/call_record.dart' show CallType;
import 'domain/repositories/call_repository.dart';
import 'domain/services/call_device_services.dart';
import 'domain/services/rtc_engine.dart';
import 'domain/usecases/accept_call.dart';
import 'domain/usecases/claim_call_alerts_auto_prompt.dart';
import 'domain/usecases/get_call_alerts_readiness.dart';
import 'domain/usecases/has_explained_call_alerts.dart';
import 'domain/usecases/dismiss_battery_advice.dart';
import 'domain/usecases/has_dismissed_battery_advice.dart';
import 'domain/usecases/mark_call_alerts_explained.dart';
import 'domain/usecases/open_call_alerts_settings.dart';
import 'domain/usecases/request_call_alerts_permission.dart';
import 'domain/usecases/cancel_call.dart';
import 'domain/usecases/end_call.dart';
import 'domain/usecases/cancel_call_gift_request.dart';
import 'domain/usecases/get_call.dart';
import 'domain/usecases/get_call_config.dart';
import 'domain/usecases/get_call_history.dart';
import 'domain/usecases/get_call_member_role.dart';
import 'domain/usecases/get_gift_catalog.dart';
import 'domain/usecases/confirm_random_match.dart';
import 'domain/usecases/get_incoming_call.dart';
import 'domain/usecases/find_random_match.dart';
import 'domain/usecases/clear_call_history.dart';
import 'domain/usecases/hide_call.dart';
import 'domain/usecases/open_call_permission_settings.dart';
import 'domain/usecases/rate_call.dart';
import 'domain/usecases/reject_call.dart';
import 'domain/usecases/request_call_gift.dart';
import 'domain/usecases/respond_to_call_gift_request.dart';
import 'domain/usecases/renew_call_token.dart';
import 'domain/usecases/report_call_activity.dart';
import 'domain/usecases/request_call_permissions.dart';
import 'domain/usecases/send_call_gift.dart';
import 'domain/usecases/send_call_heartbeat.dart';
import 'domain/usecases/skip_call_rating.dart';
import 'domain/usecases/start_call.dart';
import 'domain/usecases/watch_call_activity.dart';
import 'domain/usecases/watch_call_changes.dart';
import 'call_dock/presentation/bloc/call_dock_bloc.dart';
import 'incoming/presentation/bloc/incoming_call_bloc.dart';
import 'random/presentation/bloc/random_match_bloc.dart';
import 'random/presentation/bloc/random_match_event.dart';
import 'random/presentation/pages/random_match_page.dart';
import 'incoming/presentation/bloc/incoming_call_event.dart';
import 'incoming/presentation/widgets/incoming_call_host.dart';
import 'live_call/presentation/bloc/active_call_bloc.dart';
import 'live_call/presentation/bloc/active_call_event.dart';
import 'live_call/presentation/bloc/call_pip_bloc.dart';
import 'live_call/presentation/bloc/call_pip_event.dart';
import 'live_call/presentation/pages/live_call_page.dart';

/// Calls module: the Calls page (log, hosts online), the live call screen
/// (with the summary and the caller's rating after an answered call),
/// the incoming ring over every screen, and the app-scoped call itself
/// (`ActiveCallBloc`, Agora, the Android foreground service on channel
/// `luvzy/call_service`).
///
/// For other modules: `RandomCallAction` (and `StickyRandomCallButton`) in
/// `random/presentation/` is the one random-call control; `startCall(context,
/// StartCallRequest…)` in
/// `live_call/presentation/start_call.dart` places a call; the use cases
/// `StartCall` and `WatchCallActivity` are
/// registered here.
class CallsModule extends AppModule {
  const CallsModule();

  @override
  void register(GetIt sl) {
    sl
      // Data and device services.
      ..registerLazySingleton(() => CallRemoteDataSource(sl()))
      ..registerLazySingleton<CallRepository>(
        () => CallRepositoryImpl(remote: sl(), realtime: sl()),
        dispose: (repository) async {
          if (repository is CallRepositoryImpl) await repository.dispose();
        },
      )
      ..registerLazySingleton<CallPermissions>(PluginCallPermissions.new)
      ..registerLazySingleton<CallBackgroundService>(
        MethodChannelCallBackgroundService.new,
      )
      ..registerLazySingleton<OngoingCallControls>(
        MethodChannelOngoingCallControls.new,
      )
      ..registerLazySingleton<CallPictureInPicture>(
        MethodChannelCallPictureInPicture.new,
      )
      ..registerLazySingleton<CallRingback>(MethodChannelCallRingback.new)
      ..registerLazySingleton<CallKeyguard>(MethodChannelCallKeyguard.new)
      ..registerLazySingleton<IncomingCallSystemUi>(
        MethodChannelIncomingCallSystemUi.new,
      )
      ..registerLazySingleton<CallAlertsPermission>(
        PluginCallAlertsPermission.new,
      )
      ..registerLazySingleton<CallAlertsPreferences>(
        () => SecureCallAlertsPreferences(
          sl(),
          // The version the native push registration reported; empty until
          // this session registered (the advice then shows once more).
          appVersion: () async => sl<PushRegistrar>().appVersion ?? '',
        ),
      )
      ..registerLazySingleton<RtcEngineGatewayFactory>(
        () => AgoraRtcEngineGateway.new,
      )
      // Use cases.
      ..registerLazySingleton(() => GetCallConfig(sl()))
      ..registerLazySingleton(() => StartCall(sl()))
      ..registerLazySingleton(() => AcceptCall(sl()))
      ..registerLazySingleton(() => RejectCall(sl()))
      ..registerLazySingleton(() => CancelCall(sl()))
      ..registerLazySingleton(() => EndCall(sl()))
      ..registerLazySingleton(() => GetCall(sl()))
      ..registerLazySingleton(() => RateCall(sl()))
      ..registerLazySingleton(() => SkipCallRating(sl()))
      ..registerLazySingleton(() => SendCallHeartbeat(sl()))
      ..registerLazySingleton(() => RenewCallToken(sl()))
      ..registerLazySingleton(() => GetGiftCatalog(sl()))
      ..registerLazySingleton(() => SendCallGift(sl()))
      ..registerLazySingleton(() => RequestCallGift(sl()))
      ..registerLazySingleton(() => RespondToCallGiftRequest(sl()))
      ..registerLazySingleton(() => CancelCallGiftRequest(sl()))
      ..registerLazySingleton(() => GetIncomingCall(sl()))
      ..registerLazySingleton(() => GetCallHistory(sl()))
      ..registerLazySingleton(() => HideCall(sl()))
      ..registerLazySingleton(() => FindRandomMatch(sl()))
      ..registerLazySingleton(() => ConfirmRandomMatch(sl()))
      ..registerLazySingleton(() => ClearCallHistory(sl()))
      ..registerLazySingleton(() => WatchCallChanges(sl()))
      ..registerLazySingleton(() => WatchCallActivity(sl()))
      ..registerLazySingleton(() => ReportCallActivity(sl()))
      ..registerLazySingleton(() => GetCallMemberRole(sl()))
      ..registerLazySingleton(() => RequestCallPermissions(sl()))
      ..registerLazySingleton(() => OpenCallPermissionSettings(sl()))
      ..registerLazySingleton(() => GetCallAlertsReadiness(sl()))
      ..registerLazySingleton(() => RequestCallAlertsPermission(sl()))
      ..registerLazySingleton(() => OpenCallAlertsSettings(sl()))
      ..registerLazySingleton(() => ClaimCallAlertsAutoPrompt(sl()))
      ..registerLazySingleton(() => HasExplainedCallAlerts(sl()))
      ..registerLazySingleton(() => MarkCallAlertsExplained(sl()))
      ..registerLazySingleton(() => HasDismissedBatteryAdvice(sl()))
      ..registerLazySingleton(() => DismissBatteryAdvice(sl()))
      // App-scoped: one call and one incoming ring for the whole app.
      ..registerLazySingleton(
        () => ActiveCallBloc(
          getConfig: sl(),
          startCall: sl(),
          acceptCall: sl(),
          getCall: sl(),
          cancelCall: sl(),
          endCall: sl(),
          sendHeartbeat: sl(),
          renewToken: sl(),
          watchChanges: sl(),
          reportActivity: sl(),
          requestPermissions: sl(),
          openPermissionSettings: sl(),
          engineFactory: sl(),
          backgroundService: sl(),
          systemControls: sl(),
          pictureInPicture: sl(),
          ringback: sl(),
          getGiftCatalog: sl(),
          sendGift: sl(),
          requestGift: sl(),
          respondToGiftRequest: sl(),
          cancelGiftRequest: sl(),
        ),
        dispose: (bloc) => bloc.close(),
      )
      ..registerLazySingleton(
        () => CallPipBloc(pictureInPicture: sl()),
        dispose: (bloc) => bloc.close(),
      )
      ..registerLazySingleton(
        () => CallDockBloc(
          keyguard: sl(),
          appBlockDeferred: () {
            final status = sl<AppStatusBloc>().state;
            return status is AppStatusBlocked && status.deferred;
          },
        ),
        dispose: (bloc) => bloc.close(),
      )
      ..registerLazySingleton(
        () => IncomingCallBloc(
          getIncomingCall: sl(),
          rejectCall: sl(),
          watchChanges: sl(),
          reportActivity: sl(),
          getCall: sl(),
          systemUi: sl(),
        ),
        dispose: (bloc) => bloc.close(),
      )
      // Screen blocs.
      ..registerFactory(
        () => CallAlertsBloc(
          getMemberRole: sl(),
          getReadiness: sl(),
          requestPermission: sl(),
          openSettings: sl(),
          claimAutoPrompt: sl(),
          hasExplained: sl(),
          markExplained: sl(),
          hasDismissedBatteryAdvice: sl(),
          dismissBatteryAdvice: sl(),
          autoPrompt: false,
        ),
      )
      ..registerFactory(
        () => CallSummaryBloc(getCall: sl(), rateCall: sl(), skipRating: sl()),
      )
      ..registerFactoryParam<RandomMatchBloc, CallType, void>(
        (type, _) => RandomMatchBloc(
          findMatch: sl(),
          confirmMatch: sl(),
          getPromo: sl(),
          getWallet: sl(),
          watchWallet: sl(),
          // A sideloaded Razorpay test build never touches Play.
          playSupported: sl<PlayBillingServerFlags>().playSupported,
          queryPlayProducts: sl<PlayBillingServerFlags>().playSupported
              ? sl()
              : null,
          type: type,
        ),
      )
      ..registerFactory(
        () => CallsBloc(
          getConfig: sl(),
          getHistory: sl(),
          hideCall: sl(),
          clearCallHistory: sl(),
          getMemberRole: sl(),
          watchChanges: sl(),
          watchActivity: sl(),
          lifecycle: sl<AppLifecycle>(),
          reopenPending: () => sl<RealtimeHub>().reopenPending,
        ),
      );
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.randomCall,
      builder: (context, state) {
        final type = state.uri.queryParameters['type'] == 'audio'
            ? CallType.audio
            : CallType.video;
        return MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) =>
                  sl<RandomMatchBloc>(param1: type)
                    ..add(const RandomMatchStarted()),
            ),
            BlocProvider(create: (_) => sl<PurchaseBloc>()),
          ],
          child: const RandomMatchPage(),
        );
      },
    ),
    GoRoute(
      path: AppRoutes.liveCall,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<CallSummaryBloc>(),
        child: const LiveCallPage(),
      ),
    ),
  ];

  @override
  List<RouteBase> shellRoutes() => [
    GoRoute(
      path: AppRoutes.calls,
      builder: (context, state) => MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => sl<CallsBloc>()..add(const CallsStarted()),
          ),
          BlocProvider(
            create: (_) => sl<CallAlertsBloc>()..add(const CallAlertsStarted()),
          ),
        ],
        child: const CallsPage(),
      ),
    ),
  ];

  @override
  List<BlocProvider> rootProviders() => [
    BlocProvider<ActiveCallBloc>.value(
      value: sl<ActiveCallBloc>()..add(const ActiveCallStarted()),
    ),
    BlocProvider<CallPipBloc>.value(
      value: sl<CallPipBloc>()..add(const CallPipStarted()),
    ),
    BlocProvider<CallDockBloc>.value(value: sl<CallDockBloc>()),
    BlocProvider<IncomingCallBloc>.value(
      value: sl<IncomingCallBloc>()..add(const IncomingCallStarted()),
    ),
  ];

  @override
  Widget wrapApp(Widget child, AppNavigator navigator) => IncomingCallHost(
    router: navigator.router,
    navigatorKey: navigator.navigatorKey,
    backBlockers: navigator.backBlockers,
    child: child,
  );

  /// Calls go boy to girl: only a fully active girl account listens for
  /// incoming calls (every 3 s while in the foreground and not on a call).
  @override
  Future<void> onSessionStarted(SessionContext session) async {
    sl<CallRepository>().updateSession(session.role);
    sl<IncomingCallBloc>().add(
      IncomingCallSessionStarted(
        canReceive: session.role == 'girl' && session.isActive,
      ),
    );
  }

  @override
  Future<void> onSessionEnded() async {
    sl<CallRepository>().updateSession(null);
    sl<IncomingCallBloc>().add(const IncomingCallSessionEnded());
    // A call never outlives the session: hang up and clear the floating window.
    sl<ActiveCallBloc>().add(const ActiveCallSessionEnded());
  }
}
