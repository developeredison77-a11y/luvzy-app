import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../discovery/data/discovery_models.dart';
import '../../../discovery/presentation/state/discovery_providers.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../../profile/domain/entities/demo_state.dart';
import '../../../wallet/presentation/widgets/coin_purchase.dart';
import '../../data/call_models.dart';
import '../../data/call_repository.dart';
import '../state/call_controller.dart';
import '../widgets/call_flow.dart';
import '../widgets/call_visuals.dart';
import '../widgets/peer_avatar.dart';

class CallsScreen extends ConsumerStatefulWidget {
  const CallsScreen({super.key});
  @override
  ConsumerState<CallsScreen> createState() => _CallsScreenState();
}

class _CallsScreenState extends ConsumerState<CallsScreen> {
  /// `all` or a call kind (`incoming`, `outgoing`, `missed`).
  String _filter = 'all';

  /// Rows swiped away whose removal the server has not settled yet. Cleared
  /// once the request fails (the row comes back) or the history is reloaded.
  final Set<int> _hiding = {};

  @override
  void initState() {
    super.initState();
    // Re-check on every visit that calling is configured on the server.
    Future<void>.microtask(() => ref.invalidate(callConfigProvider));
  }

  /// Removes [record] from the log right away, then hides it on the server.
  /// A refusal or network failure restores the row and shows the reason.
  Future<void> _hide(CallPayload record) async {
    setState(() => _hiding.add(record.id));
    String? failure;
    try {
      await ref.read(callRepositoryProvider).hideCall(record.id);
    } on CustomerApiException catch (error) {
      failure = error.message;
    } catch (_) {
      failure = 'This call could not be removed. Please try again.';
    }
    // Let the frame that dropped the row finish first, so a fast refusal
    // brings back a fresh row rather than the already dismissed one.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (failure != null) {
      setState(() => _hiding.remove(record.id));
      showLocalMessage(context, failure);
      return;
    }
    // Reload so the hidden call stays gone, keeping the row out meanwhile.
    ref.invalidate(callHistoryProvider);
    try {
      await ref.read(callHistoryProvider.future);
    } catch (_) {
      // The list shows its own error state with a retry.
    }
    if (mounted) setState(() => _hiding.remove(record.id));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(demoControllerProvider);
    final girl = state.role == DemoRole.girl;
    final activeBoys = girl ? ref.watch(activeProfilesProvider) : null;
    final config = ref.watch(callConfigProvider);
    final callsUnavailable =
        config.hasError || config.valueOrNull?.enabled == false;
    final callable = ref.watch(callableProfilesProvider);
    final history = ref.watch(callHistoryProvider);
    final records = (history.valueOrNull?.items ?? const <CallPayload>[])
        .where(
          (call) =>
              !_hiding.contains(call.id) &&
              (_filter == 'all' || _kind(call) == _filter),
        )
        .toList();
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'VIDEO LOUNGE',
          title: 'Calls',
          subtitle: 'Your live calls and recent call activity.',
        ),
        if (callsUnavailable) ...[
          StateNote(
            icon: Icons.phone_disabled,
            title: 'Calls unavailable',
            message:
                'Calling is not available right now. Please try again later.',
          ),
          const SizedBox(height: 15),
        ],
        if (girl) ...[
          StateNote(
            icon: Icons.favorite_border,
            title: 'Receive calls',
            message:
                'Members call you directly. Stay online and keep the app open to receive incoming calls.',
          ),
          const SizedBox(height: 15),
          ..._activeBoys(context, ref, activeBoys!),
        ] else ...[
          AppCard(
            gradient: const LinearGradient(
              colors: [Color(0xFF321E5E), Color(0xFF201A38)],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow('MEET SOMEONE NEW'),
                      const SizedBox(height: 5),
                      Text(
                        'Random video calls',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        'Surprise connection · live video call',
                        style: const TextStyle(
                          color: AppTokens.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                GradientButton(
                  compact: true,
                  label: 'Find',
                  icon: Icons.videocam,
                  onPressed: callsUnavailable
                      ? null
                      : () => startOutgoingCall(
                          context,
                          ref,
                          type: CallType.video,
                          target: const CallTarget.random(),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          _SectionHeader(
            title: 'Available now',
            trailing: callable.hasValue
                ? EnglishText.instance.t('calls.list.active_count', {
                    'count': callable.value!.length,
                  })
                : '',
          ),
          const SizedBox(height: 8),
          callable.when(
            loading: () => const Column(
              children: [
                LoadingSkeleton(height: 66, radius: 22),
                SizedBox(height: 9),
                LoadingSkeleton(height: 66, radius: 22),
              ],
            ),
            error: (error, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StateNote(
                  icon: Icons.lock_outline,
                  title: EnglishText.instance.t(
                    'home.active.unavailable_title',
                  ),
                  message: error is CustomerApiException
                      ? error.message
                      : 'Members who are online could not be loaded.',
                ),
                const SizedBox(height: 8),
                OutlineButton(
                  label: 'Retry',
                  icon: Icons.refresh,
                  onPressed: () => ref.invalidate(callableProfilesProvider),
                ),
              ],
            ),
            data: (profiles) => profiles.isEmpty
                ? StateNote(
                    icon: Icons.people_outline,
                    title: 'No one is online right now',
                    message:
                        'Members who are available for calls appear here. Check back soon.',
                  )
                : Column(
                    children: [
                      for (final profile in profiles)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: _CallableProfileCard(
                            profile: profile,
                            enabled: !callsUnavailable,
                          ),
                        ),
                    ],
                  ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                'Call activity',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton(
              onPressed: () => context.go(AppRoutes.lounge),
              child: Text('Video lounge'),
            ),
          ],
        ),
        Wrap(
          spacing: 7,
          children: ['all', 'incoming', 'outgoing', 'missed']
              .map(
                (value) => ChoiceChip(
                  label: Text(EnglishText.instance.t('calls.filter.$value')),
                  selected: _filter == value,
                  onSelected: (_) => setState(() => _filter = value),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        if (history.isLoading && !history.hasValue)
          const LoadingSkeleton(height: 56, radius: 18)
        else if (history.hasError) ...[
          StateNote(
            icon: Icons.lock_outline,
            title: 'Call activity unavailable',
            message: history.error is CustomerApiException
                ? (history.error! as CustomerApiException).message
                : 'Your call activity could not be loaded.',
          ),
          const SizedBox(height: 8),
          OutlineButton(
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: () => ref.invalidate(callHistoryProvider),
          ),
        ] else if (records.isEmpty)
          StateNote(
            icon: Icons.history,
            title: 'No calls to show',
            message: 'Calls you make or receive will be listed here.',
          ),
        ...records.map(
          (record) => Dismissible(
            key: ValueKey(record.id),
            // Only finished calls can be removed; live ones stay put.
            direction: record.status.isTerminal
                ? DismissDirection.endToStart
                : DismissDirection.none,
            background: Container(
              alignment: AlignmentDirectional.centerEnd,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsetsDirectional.only(end: 18),
              decoration: BoxDecoration(
                color: AppTokens.danger.withValues(alpha: .2),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.delete_outline, color: AppTokens.danger),
            ),
            onDismissed: (_) => unawaited(_hide(record)),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    backgroundColor: AppTokens.surface2,
                    title: Text(record.peer.name),
                    content: Text(
                      '${_kindLine(context, record)}\n${_coinsText(context, record)}\n${_whenText(context, record)}',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text('Close'),
                      ),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _kind(record) == 'incoming'
                          ? Icons.call_received
                          : _kind(record) == 'missed'
                          ? Icons.phone_missed
                          : Icons.call_made,
                      color: _kind(record) == 'missed'
                          ? AppTokens.danger
                          : AppTokens.violet,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            record.peer.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            _kindLine(context, record),
                            style: const TextStyle(
                              color: AppTokens.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      _coinsText(context, record),
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        StateNote(
          icon: Icons.shield_outlined,
          title: 'Live calls',
          message:
              'Calls use your microphone, plus the camera for video. Coins are charged for each started minute once a call is answered.',
        ),
      ],
    );
  }
}

/// `incoming`, `outgoing` or `missed` (an incoming call that was never answered).
String _kind(CallPayload call) {
  if (call.isIncoming && call.answeredAt == null) return 'missed';
  return call.isIncoming ? 'incoming' : 'outgoing';
}

/// "incoming · 2 min": the call kind and its outcome or duration.
String _kindLine(BuildContext context, CallPayload call) =>
    EnglishText.instance.t('calls.history.line', {
      'kind': EnglishText.instance.t('calls.kind.${_kind(call)}'),
      'summary': _summary(context, call),
    });

String _summary(BuildContext context, CallPayload call) {
  final l10n = EnglishText.instance;
  if (call.answeredAt == null) {
    return l10n.t(switch (call.status) {
      CallStatus.rejected => 'calls.summary.declined',
      CallStatus.cancelled => 'calls.summary.cancelled',
      CallStatus.ringing || CallStatus.ongoing => 'calls.summary.in_progress',
      CallStatus.failed => 'calls.summary.not_connected',
      _ => 'calls.summary.no_answer',
    });
  }
  final seconds = call.durationSeconds;
  return seconds < 60
      ? l10n.t('calls.summary.seconds', {'seconds': seconds})
      : l10n.t('calls.summary.minutes', {'minutes': (seconds / 60).ceil()});
}

String _coinsText(BuildContext context, CallPayload call) {
  final l10n = EnglishText.instance;
  if (call.isIncoming) {
    return call.earningsAmount == null
        ? '—'
        : l10n.t('calls.coins.earned', {'amount': call.earningsAmount});
  }
  if (!call.isBillable) {
    return call.answeredAt == null ? '—' : 'Free';
  }
  return call.coinsCharged == 0
      ? '—'
      : l10n.t('calls.coins.charged', {'coins': call.coinsCharged});
}

String _whenText(BuildContext context, CallPayload call) {
  final at = call.createdAt?.toLocal();
  if (at == null) return '';
  const months = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];
  final l10n = EnglishText.instance;
  final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final minute = at.minute.toString().padLeft(2, '0');
  return l10n.t('calls.when.format', {
    'day': at.day,
    'month': l10n.t('common.month_short.${months[at.month - 1]}'),
    'hour': hour,
    'minute': minute,
    'period': l10n.t(at.hour < 12 ? 'common.time.am' : 'common.time.pm'),
  });
}

extension on _CallsScreenState {
  List<Widget> _activeBoys(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<ActiveProfilesResult> active,
  ) => active.when(
    loading: () => const [LoadingSkeleton(height: 66, radius: 22)],
    error: (error, _) => [
      StateNote(
        icon: Icons.lock_outline,
        title: 'Members unavailable',
        message: error is CustomerApiException
            ? error.message
            : 'Members who are online could not be loaded.',
      ),
      const SizedBox(height: 8),
      OutlineButton(
        label: 'Retry',
        icon: Icons.refresh,
        onPressed: () => ref.invalidate(activeProfilesProvider),
      ),
    ],
    data: (result) => result.profiles.isEmpty
        ? [
            StateNote(
              icon: Icons.people_outline,
              title: 'No one is online right now',
              message: EnglishText.instance.t(
                'calls.list.active_empty_message',
              ),
            ),
          ]
        : [
            for (final person in result.profiles)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ActiveMemberCard(person: person),
              ),
          ],
  );
}

/// Active member with the interest toggle girls use to connect.
class _ActiveMemberCard extends ConsumerWidget {
  const _ActiveMemberCard({required this.person});
  final ActiveProfile person;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCard(
    child: Row(
      children: [
        PeerAvatar(name: person.name, photoUrl: person.photo, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                person.title,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                'Online now',
                style: const TextStyle(color: AppTokens.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: () async {
            final error = await ref
                .read(activeProfilesProvider.notifier)
                .setInterest(person.profileKey, !person.interested);
            if (!context.mounted) return;
            showLocalMessage(
              context,
              error ??
                  (person.interested
                      ? EnglishText.instance.t(
                          'discovery.toast.interest_withdrawn',
                        )
                      : EnglishText.instance.t(
                          'discovery.toast.interest_sent',
                          {'name': person.name},
                        )),
            );
          },
          child: Text(
            EnglishText.instance.t(
              person.interested
                  ? 'discovery.action.undo'
                  : 'discovery.action.interest',
            ),
          ),
        ),
      ],
    ),
  );
}

class _CallableProfileCard extends ConsumerWidget {
  const _CallableProfileCard({required this.profile, required this.enabled});
  final CallableProfile profile;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rate = profile.videoRate ?? profile.audioRate;
    return AppCard(
      child: Row(
        children: [
          PeerAvatar(name: profile.name, photoUrl: profile.photo, size: 45),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.age == null
                      ? profile.name
                      : '${profile.name}, ${profile.age}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  rate == null
                      ? 'Free · online'
                      : EnglishText.instance.t('calls.list.rate_online', {
                          'rate': rate,
                        }),
                  style: const TextStyle(color: AppTokens.muted, fontSize: 11),
                ),
              ],
            ),
          ),
          if (profile.audioAvailable)
            IconButton(
              onPressed: enabled
                  ? () => startOutgoingCall(
                      context,
                      ref,
                      type: CallType.audio,
                      target: CallTarget.profile(profile.profileKey),
                      peerName: profile.name,
                      peerPhoto: profile.photo,
                      peerAge: profile.age,
                      rate: profile.audioRate,
                      free: profile.audioRate == null,
                    )
                  : null,
              icon: const Icon(Icons.call_outlined, color: AppTokens.violet),
              tooltip: 'Audio call',
            ),
          if (profile.videoAvailable)
            IconButton(
              onPressed: enabled
                  ? () => startOutgoingCall(
                      context,
                      ref,
                      type: CallType.video,
                      target: CallTarget.profile(profile.profileKey),
                      peerName: profile.name,
                      peerPhoto: profile.photo,
                      peerAge: profile.age,
                      rate: profile.videoRate,
                      free: profile.videoRate == null,
                    )
                  : null,
              icon: const Icon(
                Icons.videocam_outlined,
                color: AppTokens.violet,
              ),
              tooltip: 'Video call',
            ),
        ],
      ),
    );
  }
}

class LoungeScreen extends ConsumerWidget {
  const LoungeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final girl = state.role == DemoRole.girl;
    final active = ref.watch(activeProfilesProvider);
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'THE VIDEO LOUNGE',
          title: EnglishText.instance.t(
            girl ? 'home.active.title_girl' : 'calls.lounge.title_boy',
          ),
          subtitle: 'An introduction is more personal face-to-face.',
        ),
        if (girl)
          StateNote(
            icon: Icons.favorite_border,
            title: 'Send interest to connect',
            message: 'Girl accounts cannot start calls.',
          ),
        if (!girl)
          AppCard(
            gradient: const LinearGradient(
              colors: [Color(0xFF351D61), Color(0xFF171B35)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow('LOCAL CAMERA PREVIEW'),
                const SizedBox(height: 7),
                Text(
                  'Go live',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Preview a live room using your camera. Nothing is broadcast.',
                  style: const TextStyle(color: AppTokens.muted),
                ),
                const SizedBox(height: 12),
                GradientButton(
                  label: 'Start live preview',
                  icon: Icons.sensors,
                  onPressed: () => context.push('/live-preview'),
                ),
              ],
            ),
          ),
        const SizedBox(height: 15),
        ...active.when(
          loading: () => const [LoadingSkeleton(height: 66, radius: 22)],
          error: (error, _) => [
            StateNote(
              icon: Icons.lock_outline,
              title: 'Members unavailable',
              message: error is CustomerApiException
                  ? error.message
                  : 'Members who are online could not be loaded.',
            ),
            const SizedBox(height: 8),
            OutlineButton(
              label: 'Retry',
              icon: Icons.refresh,
              onPressed: () => ref.invalidate(activeProfilesProvider),
            ),
          ],
          data: (result) => [
            if (result.profiles.isEmpty)
              StateNote(
                icon: Icons.people_outline,
                title: 'No one is online right now',
                message: EnglishText.instance.t(
                  'calls.list.active_empty_message',
                ),
              ),
            for (final person in result.profiles)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: AppCard(
                  child: Row(
                    children: [
                      PeerAvatar(
                        name: person.name,
                        photoUrl: person.photo,
                        size: 45,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          '${person.title}\n${'Online now'}',
                          style: const TextStyle(height: 1.5),
                        ),
                      ),
                      if (girl)
                        TextButton(
                          onPressed: () async {
                            final error = await ref
                                .read(activeProfilesProvider.notifier)
                                .setInterest(
                                  person.profileKey,
                                  !person.interested,
                                );
                            if (!context.mounted) return;
                            showLocalMessage(
                              context,
                              error ??
                                  (person.interested
                                      ? EnglishText.instance.t(
                                          'discovery.toast.interest_withdrawn',
                                        )
                                      : EnglishText.instance.t(
                                          'discovery.toast.interest_sent',
                                          {'name': person.name},
                                        )),
                            );
                          },
                          child: Text(
                            EnglishText.instance.t(
                              person.interested
                                  ? 'discovery.action.undo'
                                  : 'discovery.action.interest',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        StateNote(
          icon: Icons.privacy_tip_outlined,
          title: 'No remote callers',
          message:
              'Camera preview is local to this device. Nothing is broadcast from this screen.',
        ),
      ],
    );
  }
}

/// Live call screen (formerly the local call preview). Renders the state of
/// [activeCallProvider]: ringing, connected, reconnecting and ended.
class CallPreviewScreen extends ConsumerStatefulWidget {
  const CallPreviewScreen({super.key});
  @override
  ConsumerState<CallPreviewScreen> createState() => _CallPreviewScreenState();
}

class _CallPreviewScreenState extends ConsumerState<CallPreviewScreen> {
  late final ActiveCallController _controller;
  bool _left = false;

  // The overlay sections the floating preview must clear; measured after layout.
  final _topKey = GlobalKey();
  final _bottomKey = GlobalKey();
  double? _topHeight;
  double? _bottomHeight;

  void _measureSections() {
    if (!mounted) return;
    final top = _topKey.currentContext?.size?.height;
    final bottom = _bottomKey.currentContext?.size?.height;
    final changed =
        (top != null &&
            (_topHeight == null || (top - _topHeight!).abs() > 0.5)) ||
        (bottom != null &&
            (_bottomHeight == null || (bottom - _bottomHeight!).abs() > 0.5));
    if (changed) {
      setState(() {
        _topHeight = top ?? _topHeight;
        _bottomHeight = bottom ?? _bottomHeight;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = ref.read(activeCallProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final call = ref.read(activeCallProvider);
      // Opened without a live call (e.g. after a restart): nothing to show. A
      // call that already failed to connect leaves with its reason.
      if (!call.active) {
        _leave(call.phase == CallPhase.ended ? call.endMessage : null);
      }
    });
  }

  @override
  void dispose() {
    // Never leave a call running without its screen. Deferred because state
    // must not change while the widget tree is being torn down.
    if (_controller.isActive) {
      final controller = _controller;
      scheduleMicrotask(() => unawaited(controller.hangUp()));
    }
    super.dispose();
  }

  void _leave(String? message) {
    if (_left || !mounted) return;
    _left = true;
    final messenger = ScaffoldMessenger.of(context);
    _controller.reset();
    context.pop();
    if (message != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    listenPurchaseResults(context, ref);
    ref.listen<ActiveCallState>(activeCallProvider, (previous, next) {
      if (next.phase == CallPhase.ended) {
        _leave(next.endMessage);
      } else if (previous?.active == true && next.phase == CallPhase.idle) {
        // The call never got placed (the server refused it); the caller shows
        // the reason.
        _leave(null);
      }
    });
    final call = ref.watch(activeCallProvider);
    final peer = call.call?.peer;
    final peerName = peer?.name ?? '';
    final video = call.call?.isVideo ?? true;
    final ringing =
        call.phase == CallPhase.starting || call.phase == CallPhase.ringing;
    final remote = video && !call.reconnecting
        ? _controller.remoteView()
        : null;
    final local = video && !call.cameraOff ? _controller.localView() : null;
    final payload = call.call;
    final isCaller = payload != null && !payload.isIncoming;
    final billable = payload?.isBillable ?? false;
    final rate = payload?.rateCoinsPerMinute ?? 0;
    final balance = call.balance;
    // An incoming call is already answered by us: it connects, it does not ring.
    final connectingIncoming = ringing && payload != null && payload.isIncoming;
    final l10n = EnglishText.instance;
    // The other member's name, or "the other person" while it is unknown.
    final Object otherName = peer?.name ?? {'t': 'calls.live.other_person'};
    final String chip;
    final Color chipColor;
    if (call.phase == CallPhase.ending) {
      chip = 'ENDING';
      chipColor = callEndRed;
    } else if (connectingIncoming) {
      chip = 'CONNECTING';
      chipColor = AppTokens.violet;
    } else if (ringing) {
      chip = 'RINGING';
      chipColor = AppTokens.gold;
    } else if (call.reconnecting) {
      chip = 'RECONNECTING';
      chipColor = AppTokens.gold;
    } else {
      chip = 'LIVE';
      chipColor = AppTokens.good;
    }
    final String headline;
    final String subline;
    if (connectingIncoming) {
      headline = 'Connecting…';
      subline = l10n.t('calls.live.joining', {'name': otherName});
    } else if (ringing) {
      headline = l10n.t('calls.screen.heading_calling', {'name': peerName});
      subline = 'Waiting for them to answer';
    } else if (call.reconnecting) {
      headline = 'Reconnecting…';
      subline = 'Trying to restore the connection';
    } else if (video) {
      headline = 'Waiting for video…';
      subline = l10n.t('calls.live.connecting_to', {'name': otherName});
    } else {
      headline = peerName;
      subline = 'Audio call in progress';
    }
    final showRemote = remote != null && !ringing && !call.reconnecting;
    final showCenter = !showRemote;
    final mm = (call.elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final ss = (call.elapsedSeconds % 60).toString().padLeft(2, '0');
    final age = peer?.age;
    final subtitleParts = <String>[
      if (age != null) l10n.t('calls.live.age', {'age': age}),
      if (!ringing) '$mm:$ss',
      if (!ringing && isCaller && billable)
        l10n.t('home.active.rate_per_minute', {'rate': rate}),
    ];
    final String footer;
    if (connectingIncoming) {
      footer = l10n.t(
        video
            ? 'calls.live.footer_connecting_video'
            : 'calls.live.footer_connecting_audio',
      );
    } else if (ringing) {
      footer = l10n.t(
        isCaller && billable
            ? 'calls.live.footer_ringing_paid'
            : 'calls.live.footer_ringing',
      );
    } else {
      footer = l10n.t(
        video ? 'calls.live.footer_live_video' : 'calls.live.footer_live_audio',
        {'name': otherName},
      );
    }
    final coinLine = _coinLine(
      l10n,
      isCaller: isCaller,
      billable: billable,
      balance: balance,
      rate: rate,
      earnings: payload?.earningsAmount,
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_controller.hangUp());
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: callOverlayStyle,
        child: Scaffold(
          backgroundColor: AppTokens.background,
          body: LayoutBuilder(
            builder: (context, box) {
              final compact = box.maxHeight < 520;
              final scale =
                  MediaQuery.textScalerOf(
                    context,
                  ).scale(14).clamp(14, 28).toDouble() /
                  14;
              // Short phones with big text or a banner: drop the footer line
              // and use slightly smaller buttons so the controls always fit.
              final tight =
                  box.maxHeight < 700 && (scale > 1.15 || call.lowBalance);
              final landscape = box.maxWidth > box.maxHeight;
              final basePreview = landscape
                  ? (compact ? const Size(128, 88) : const Size(168, 116))
                  : const Size(112, 158);
              // Shrink the preview (down to 60%) when the space between the
              // measured top and bottom sections is smaller than it.
              final insets = MediaQuery.paddingOf(context);
              final gap =
                  box.maxHeight -
                  insets.top -
                  insets.bottom -
                  (_topHeight ?? 0) -
                  (_bottomHeight ?? 0) -
                  24;
              final fit = (_topHeight == null || _bottomHeight == null)
                  ? 1.0
                  : (gap / basePreview.height).clamp(0.6, 1.0);
              final previewSize = basePreview * fit;
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _measureSections(),
              );
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (showRemote) ...[
                    remote,
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xBB090B18),
                            Colors.transparent,
                            Color(0xDD090B18),
                          ],
                        ),
                      ),
                    ),
                  ] else
                    CallBackdrop(photoUrl: peer?.photo),
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          children: [
                            Column(
                              key: _topKey,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _CallTopBar(
                                  compact: compact,
                                  name: peerName,
                                  photoUrl: peer?.photo,
                                  video: video,
                                  subtitle: subtitleParts.join(' · '),
                                  chip: chip,
                                  chipColor: chipColor,
                                ),
                                _CoinPill(
                                  compact: compact,
                                  text: coinLine,
                                  low: call.lowBalance,
                                  onAddCoins: isCaller && billable
                                      ? () => showCoinPackSheet(context, ref)
                                      : null,
                                ),
                              ],
                            ),
                            Expanded(
                              child: showCenter
                                  ? _CallCenter(
                                      name: peerName,
                                      photoUrl: peer?.photo,
                                      headline: headline,
                                      subline: subline,
                                      // The ripple belongs to ringing and
                                      // connecting only.
                                      pulse: ringing,
                                      audioClock: !video && !ringing
                                          ? '$mm:$ss'
                                          : null,
                                      compact: compact,
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            Column(
                              key: _bottomKey,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (call.lowBalance)
                                  Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      compact ? 4 : 10,
                                    ),
                                    child: Center(
                                      heightFactor: 1,
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          // Leave the preview's side corner
                                          // slots free.
                                          maxWidth: compact && video
                                              ? box.maxWidth -
                                                    2 * (previewSize.width + 14)
                                              : double.infinity,
                                        ),
                                        child: StateNote(
                                          icon: Icons.warning_amber_rounded,
                                          color: AppTokens.gold,
                                          title: l10n.t(
                                            'calls.screen.low_balance',
                                          ),
                                          message: call.secondsRemaining != null
                                              ? l10n.t(
                                                  'calls.live.low_seconds',
                                                  {
                                                    'seconds':
                                                        call.secondsRemaining,
                                                  },
                                                )
                                              : l10n.t(
                                                  'calls.live.low_unknown',
                                                ),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (!compact && !tight)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    child: Text(
                                      footer,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                _CallControls(
                                  video: video,
                                  muted: call.muted,
                                  speakerOn: call.speakerOn,
                                  cameraOff: call.cameraOff,
                                  compact: compact,
                                  tight: tight,
                                  onMute: _controller.toggleMute,
                                  onSpeaker: _controller.toggleSpeaker,
                                  onCamera: _controller.toggleCamera,
                                  onFlip: _controller.switchCamera,
                                  onEnd: _controller.hangUp,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (video)
                    _DraggablePreview(
                      area: box.biggest,
                      insets: insets,
                      size: previewSize,
                      // Measured sections (estimates until the first layout).
                      topReserve:
                          (_topHeight ?? (compact ? 70 : 112) * scale) + 8,
                      bottomReserve:
                          (_bottomHeight ??
                              (compact ? 96 : 224) * (0.7 + 0.3 * scale)) +
                          8,
                      child:
                          local ??
                          _PreviewPlaceholder(cameraOff: call.cameraOff),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static String _coinLine(
    EnglishText l10n, {
    required bool isCaller,
    required bool billable,
    required int? balance,
    required int rate,
    required String? earnings,
  }) {
    if (!isCaller) {
      return earnings == null
          ? 'Call in progress'
          : l10n.t('calls.live.coin_line_earned', {'amount': earnings});
    }
    if (!billable) return 'Free call';
    return l10n.t('calls.live.coin_line_balance', {
      'balance': balance ?? '—',
      'rate': rate,
    });
  }
}

/// Peer avatar, name, status chip and the running time.
class _CallTopBar extends StatelessWidget {
  const _CallTopBar({
    required this.compact,
    required this.name,
    required this.photoUrl,
    required this.video,
    required this.subtitle,
    required this.chip,
    required this.chipColor,
  });
  final bool compact;
  final String name;
  final String? photoUrl;
  final bool video;
  final String subtitle;
  final String chip;
  final Color chipColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, compact ? 4 : 8, 16, compact ? 2 : 6),
    child: Row(
      children: [
        PeerAvatar(
          name: name,
          photoUrl: photoUrl,
          size: compact ? 36 : 42,
          border: true,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                EnglishText.instance.t(
                  video ? 'calls.live.title_video' : 'calls.live.title_audio',
                  {'name': name},
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  shadows: [Shadow(blurRadius: 8, color: Colors.black45)],
                ),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _StatusChip(label: chip, color: chipColor),
      ],
    ),
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.7)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
      ],
    ),
  );
}

/// Coin balance (caller), earnings (host) or "Free call", with the add-coins
/// action for a paying caller.
class _CoinPill extends StatelessWidget {
  const _CoinPill({
    required this.text,
    required this.low,
    required this.compact,
    this.onAddCoins,
  });
  final bool compact;
  final String text;
  final bool low;
  final VoidCallback? onAddCoins;

  @override
  Widget build(BuildContext context) {
    final border = low ? AppTokens.gold : Colors.white.withValues(alpha: 0.2);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          key: const ValueKey('coin-pill'),
          constraints: BoxConstraints(minHeight: compact ? 36 : 40),
          padding: EdgeInsetsDirectional.only(
            start: 12,
            end: onAddCoins == null ? 14 : 2,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.monetization_on_outlined,
                color: AppTokens.gold,
                size: 20,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              if (onAddCoins != null)
                IconButton(
                  onPressed: onAddCoins,
                  icon: const Icon(Icons.add_circle_outline),
                  tooltip: 'Add coins',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Large avatar with ripple, headline and subline; on audio calls also the
/// live clock and a sound wave.
class _CallCenter extends StatelessWidget {
  const _CallCenter({
    required this.name,
    required this.photoUrl,
    required this.headline,
    required this.subline,
    required this.pulse,
    required this.audioClock,
    required this.compact,
  });
  final String name;
  final String? photoUrl;
  final String headline;
  final String subline;
  final bool pulse;
  final String? audioClock;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final avatar = math.max(
        64.0,
        math.min(
          compact ? 110.0 : 190.0,
          math.min(box.maxWidth * 0.42, box.maxHeight * 0.34),
        ),
      );
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: math.max(200.0, box.maxWidth - 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PulseAvatar(
                  name: name,
                  photoUrl: photoUrl,
                  size: avatar,
                  animate: pulse,
                  avatarKey: const ValueKey('call-center-avatar'),
                ),
                const SizedBox(height: 8),
                // Only the status text is a live region. The per-second clock
                // below must not be, or screen readers would read it out
                // every second.
                Semantics(
                  liveRegion: true,
                  container: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        headline,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          shadows: [
                            Shadow(blurRadius: 10, color: Colors.black54),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subline,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                if (audioClock != null) ...[
                  const SizedBox(height: 14),
                  Semantics(
                    key: const ValueKey('audio-clock-semantics'),
                    container: true,
                    label: 'Call duration',
                    value: audioClock,
                    excludeSemantics: true,
                    child: Text(
                      audioClock!,
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w300,
                        letterSpacing: 2,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const SoundWave(),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Mute, speaker, camera, flip and the prominent End call button.
class _CallControls extends StatelessWidget {
  const _CallControls({
    required this.video,
    required this.muted,
    required this.speakerOn,
    required this.cameraOff,
    required this.compact,
    required this.tight,
    required this.onMute,
    required this.onSpeaker,
    required this.onCamera,
    required this.onFlip,
    required this.onEnd,
  });
  final bool video;
  final bool muted;
  final bool speakerOn;
  final bool cameraOff;
  final bool compact;
  final bool tight;
  final VoidCallback onMute;
  final VoidCallback onSpeaker;
  final VoidCallback onCamera;
  final VoidCallback onFlip;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final l10n = EnglishText.instance;
      final dense = compact || tight;
      final small = compact ? 44.0 : (dense ? 48.0 : 56.0);
      final count = video ? 4 : 2;
      final inner = box.maxWidth - 32;
      // Every secondary button gets an equal slot so the row never wraps on a
      // narrow phone; captions shrink to fit their slot.
      final slot = math
          .max(
            56.0,
            math.min(
              88.0,
              (inner - 12 * (count - 1) - (compact ? 90 : 0)) / (count),
            ),
          )
          .toDouble();
      final secondary = <Widget>[
        CallRoundButton(
          icon: muted ? Icons.mic_off : Icons.mic_none,
          label: l10n.t(muted ? 'calls.live.mic_muted' : 'calls.live.mic'),
          semanticLabel: l10n.t(
            muted ? 'calls.live.unmute_semantic' : 'calls.live.mute_semantic',
          ),
          active: muted,
          size: small,
          width: slot,
          onTap: onMute,
        ),
        CallRoundButton(
          icon: speakerOn
              ? Icons.volume_up_outlined
              : Icons.volume_down_outlined,
          label: l10n.t(
            speakerOn ? 'calls.screen.speaker' : 'calls.screen.speaker_off',
          ),
          semanticLabel: l10n.t(
            speakerOn ? 'calls.screen.speaker_on' : 'calls.screen.speaker_off',
          ),
          active: speakerOn,
          size: small,
          width: slot,
          onTap: onSpeaker,
        ),
        if (video) ...[
          CallRoundButton(
            icon: cameraOff
                ? Icons.videocam_off_outlined
                : Icons.videocam_outlined,
            label: l10n.t(
              cameraOff ? 'calls.screen.camera_off' : 'calls.screen.camera',
            ),
            semanticLabel: l10n.t(
              cameraOff
                  ? 'calls.live.camera_on_semantic'
                  : 'calls.live.camera_off_semantic',
            ),
            active: cameraOff,
            size: small,
            width: slot,
            onTap: onCamera,
          ),
          CallRoundButton(
            icon: Icons.cameraswitch_outlined,
            label: 'Flip',
            semanticLabel: 'Switch camera',
            size: small,
            width: slot,
            onTap: onFlip,
          ),
        ],
      ];
      final end = Tooltip(
        message: 'End call',
        excludeFromSemantics: true,
        child: CallRoundButton(
          icon: Icons.call_end,
          label: 'End call',
          semanticLabel: 'End call',
          background: callEndRed,
          size: compact
              ? 54
              : tight
              ? 64
              : 72,
          onTap: onEnd,
        ),
      );
      return Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          compact ? 2 : (dense ? 6 : 12),
          16,
          compact ? 6 : (dense ? 10 : 20),
        ),
        child: compact
            ? Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [...secondary, end],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: secondary,
                  ),
                  SizedBox(height: dense ? 10 : 14),
                  end,
                ],
              ),
      );
    },
  );
}

class _PreviewPlaceholder extends StatelessWidget {
  const _PreviewPlaceholder({required this.cameraOff});
  final bool cameraOff;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppTokens.surface3, AppTokens.surface],
      ),
    ),
    child: Center(
      child: Icon(
        cameraOff ? Icons.videocam_off_outlined : Icons.person_outline,
        size: 34,
        color: AppTokens.muted,
      ),
    ),
  );
}

enum _Corner { topLeft, topRight, bottomLeft, bottomRight }

/// Floating local preview. Dragged freely (kept on screen) and, on release,
/// glides to the nearest corner.
class _DraggablePreview extends StatefulWidget {
  const _DraggablePreview({
    required this.area,
    required this.insets,
    required this.size,
    required this.topReserve,
    required this.bottomReserve,
    required this.child,
  });
  final Size area;
  final EdgeInsets insets;
  final Size size;

  /// Space kept free at the top and bottom of the corner slots (top bar and
  /// controls); a drag may still cross it.
  final double topReserve;
  final double bottomReserve;
  final Widget child;

  @override
  State<_DraggablePreview> createState() => _DraggablePreviewState();
}

class _DraggablePreviewState extends State<_DraggablePreview> {
  static const _margin = 12.0;
  _Corner _corner = _Corner.topRight;

  /// Top-left while the finger is down; null when resting in a corner.
  Offset? _drag;

  /// Glide only to a corner chosen by a release; layout changes (a measured
  /// section, rotation) move the preview at once.
  bool _glide = false;

  @override
  void didUpdateWidget(_DraggablePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.area != widget.area ||
        oldWidget.insets != widget.insets ||
        oldWidget.size != widget.size ||
        oldWidget.topReserve != widget.topReserve ||
        oldWidget.bottomReserve != widget.bottomReserve) {
      _glide = false;
    }
  }

  Rect get _bounds {
    final a = widget.area;
    final i = widget.insets;
    final s = widget.size;
    final left = i.left + _margin;
    final top = i.top + _margin;
    return Rect.fromLTRB(
      left,
      top,
      math.max(left, a.width - i.right - _margin - s.width),
      math.max(top, a.height - i.bottom - _margin - s.height),
    );
  }

  Offset _clamp(Offset o) {
    final b = _bounds;
    return Offset(o.dx.clamp(b.left, b.right), o.dy.clamp(b.top, b.bottom));
  }

  Offset _cornerOffset(_Corner corner) {
    final b = _bounds;
    final a = widget.area;
    final i = widget.insets;
    final s = widget.size;
    final topY = i.top + widget.topReserve;
    final bottomY = a.height - i.bottom - widget.bottomReserve - s.height;
    final left = corner == _Corner.topLeft || corner == _Corner.bottomLeft;
    final top = corner == _Corner.topLeft || corner == _Corner.topRight;
    return _clamp(
      Offset(left ? b.left : b.right, top ? topY : math.max(topY, bottomY)),
    );
  }

  void _snap() {
    final current = _drag;
    if (current == null) return;
    final center =
        current + Offset(widget.size.width / 2, widget.size.height / 2);
    final left = center.dx < widget.area.width / 2;
    final top = center.dy < widget.area.height / 2;
    setState(() {
      _drag = null;
      _glide = true;
      _corner = top
          ? (left ? _Corner.topLeft : _Corner.topRight)
          : (left ? _Corner.bottomLeft : _Corner.bottomRight);
    });
  }

  @override
  Widget build(BuildContext context) {
    final position = _drag != null ? _clamp(_drag!) : _cornerOffset(_corner);
    final animate =
        _glide && _drag == null && !MediaQuery.disableAnimationsOf(context);
    return AnimatedPositioned(
      duration: animate ? const Duration(milliseconds: 240) : Duration.zero,
      curve: Curves.easeOutCubic,
      left: position.dx,
      top: position.dy,
      width: widget.size.width,
      height: widget.size.height,
      child: Semantics(
        label: 'Your camera preview. Drag to move it.',
        child: GestureDetector(
          key: const ValueKey('local-preview'),
          onPanStart: (_) =>
              setState(() => _drag = _drag ?? _cornerOffset(_corner)),
          onPanUpdate: (details) => setState(
            () => _drag = _clamp(
              (_drag ?? _cornerOffset(_corner)) + details.delta,
            ),
          ),
          onPanEnd: (_) => _snap(),
          onPanCancel: _snap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 1.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x88000000),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16.5),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class LivePreviewScreen extends StatelessWidget {
  const LivePreviewScreen({super.key});
  @override
  Widget build(BuildContext context) => const _LivePreviewBody();
}

class _LivePreviewBody extends StatefulWidget {
  const _LivePreviewBody();
  @override
  State<_LivePreviewBody> createState() => _LivePreviewBodyState();
}

class _LivePreviewBodyState extends State<_LivePreviewBody> {
  CameraController? _camera;
  String? _message;
  bool _started = false;
  bool _off = false;
  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _started = true;
      _message = 'Starting a local camera preview…';
    });
    try {
      final cameras = await availableCameras();
      final frontCameras = cameras
          .where((camera) => camera.lensDirection == CameraLensDirection.front)
          .toList();
      final selected = frontCameras.isNotEmpty
          ? frontCameras.first
          : (cameras.isNotEmpty ? cameras.first : null);
      if (selected == null) {
        throw CameraException('no-camera', 'No camera is available.');
      }
      final camera = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await camera.initialize();
      if (mounted) {
        setState(() {
          _camera = camera;
          _message = 'Local preview only · nothing is being broadcast.';
        });
      } else {
        await camera.dispose();
      }
    } on CameraException catch (error) {
      if (mounted) {
        setState(
          () =>
              _message = error.description ?? 'Camera permission unavailable.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTokens.background,
    appBar: AppBar(
      title: Text('Live preview · demo'),
      leading: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Icons.close),
      ),
    ),
    body: Column(
      children: [
        Expanded(
          child: _camera != null && _camera!.value.isInitialized && !_off
              ? CameraPreview(_camera!)
              : Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.videocam_off_outlined,
                        size: 55,
                        color: AppTokens.violet,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _message ?? 'Nothing is broadcast from this screen.',
                        style: const TextStyle(color: AppTokens.muted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Text(
                _message ??
                    'Camera permission is requested only when you start.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTokens.muted),
              ),
              const SizedBox(height: 12),
              if (!_started)
                GradientButton(
                  label: 'Start local preview',
                  icon: Icons.videocam,
                  onPressed: _start,
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlineButton(
                        label: EnglishText.instance.t(
                          _off
                              ? 'calls.screen.camera_on'
                              : 'calls.screen.camera_off',
                        ),
                        onPressed: () => setState(() => _off = !_off),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: GradientButton(
                        label: 'End preview',
                        icon: Icons.stop,
                        onPressed: () => context.pop(),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.trailing});
  final String title;
  final String trailing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
      ),
      Text(
        trailing,
        style: const TextStyle(color: AppTokens.violet, fontSize: 11),
      ),
    ],
  );
}
