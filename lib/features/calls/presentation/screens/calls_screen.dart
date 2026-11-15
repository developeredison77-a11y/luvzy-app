import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/navigation/app_navigation.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../discovery/domain/entities/person.dart';
import '../../../discovery/data/datasources/local_profile_data_source.dart';
import '../../data/datasources/local_call_data_source.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../../profile/domain/entities/demo_state.dart';

class CallsScreen extends ConsumerStatefulWidget {
  const CallsScreen({super.key});
  @override
  ConsumerState<CallsScreen> createState() => _CallsScreenState();
}

class _CallsScreenState extends ConsumerState<CallsScreen> {
  String _filter = 'All';
  final Set<String> _removedRecords = {};
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(demoControllerProvider);
    final controller = ref.read(demoControllerProvider.notifier);
    final girl = state.role == DemoRole.girl;
    final people = controller.availablePeople;
    final filtered = demoCallRecords
        .where(
          (record) =>
              !_removedRecords.contains(record.$1) &&
              (_filter == 'All' ||
                  record.$2.toLowerCase() == _filter.toLowerCase()),
        )
        .toList();
    return PageScroll(
      children: [
        const PageHeading(
          eyebrow: 'VIDEO LOUNGE',
          title: 'Calls',
          subtitle: 'Sample activity · no connected callers.',
        ),
        if (girl) ...[
          const StateNote(
            icon: Icons.favorite_border,
            title: 'Connect with active boys',
            message:
                'Girl demo accounts can send or withdraw interest. Calling is unavailable for this account.',
          ),
          const SizedBox(height: 15),
          ...people.map(
            (person) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Row(
                  children: [
                    ProfileAvatar(person: person, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${person.name}, ${person.age}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '${person.city} · online · demo',
                            style: const TextStyle(
                              color: AppTokens.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        controller.toggleInterest(person.id);
                        showLocalMessage(
                          context,
                          state.sentInterests.contains(person.id)
                              ? 'Interest withdrawn · demo only.'
                              : 'Interest sent · demo only.',
                        );
                      },
                      child: Text(
                        state.sentInterests.contains(person.id)
                            ? 'Undo'
                            : 'Interest',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ] else ...[
          AppCard(
            gradient: const LinearGradient(
              colors: [Color(0xFF321E5E), Color(0xFF201A38)],
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow('MEET SOMEONE NEW'),
                      SizedBox(height: 5),
                      Text(
                        'Random video calls',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        'Surprise connection · call preview only',
                        style: TextStyle(color: AppTokens.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                GradientButton(
                  compact: true,
                  label: 'Find',
                  icon: Icons.videocam,
                  onPressed: people.isEmpty
                      ? null
                      : () {
                          final person =
                              people[DateTime.now().millisecondsSinceEpoch %
                                  people.length];
                          _confirmCall(
                            context,
                            person,
                            controller.callRate(person.id),
                            state.walletCoins,
                          );
                        },
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          _SectionHeader(
            title: 'Available demo profiles',
            trailing: '${people.length} active',
          ),
          const SizedBox(height: 8),
          ...people.map(
            (person) => Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: AppCard(
                child: Row(
                  children: [
                    ProfileAvatar(person: person, size: 45),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${person.name}, ${person.age}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '${person.city} · ${controller.callRate(person.id)} coins/min',
                            style: const TextStyle(
                              color: AppTokens.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _confirmCall(
                        context,
                        person,
                        controller.callRate(person.id),
                        state.walletCoins,
                      ),
                      icon: const Icon(
                        Icons.videocam_outlined,
                        color: AppTokens.violet,
                      ),
                      tooltip: 'Preview call',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Call activity · fictional sample',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(
              onPressed: () => context.go(AppRoutes.lounge),
              child: const Text('Video lounge'),
            ),
          ],
        ),
        Wrap(
          spacing: 7,
          children: ['All', 'Incoming', 'Outgoing', 'Missed']
              .map(
                (value) => ChoiceChip(
                  label: Text(value),
                  selected: _filter == value,
                  onSelected: (_) => setState(() => _filter = value),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        ...filtered.map(
          (record) => Dismissible(
            key: ValueKey(record.$1),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.only(right: 18),
              decoration: BoxDecoration(
                color: AppTokens.danger.withValues(alpha: .2),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.delete_outline, color: AppTokens.danger),
            ),
            onDismissed: (_) => setState(() => _removedRecords.add(record.$1)),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    backgroundColor: AppTokens.surface2,
                    title: Text(record.$1),
                    content: Text(
                      '${record.$2} · ${record.$3}\n${record.$4} sample coins\n\nThis is fictional call history. No money or call was processed.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      record.$2 == 'incoming'
                          ? Icons.call_received
                          : record.$2 == 'missed'
                          ? Icons.phone_missed
                          : Icons.call_made,
                      color: record.$2 == 'missed'
                          ? AppTokens.danger
                          : AppTokens.violet,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            record.$1,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${record.$2} · ${record.$3}',
                            style: const TextStyle(
                              color: AppTokens.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${record.$4} coins',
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
        const StateNote(
          icon: Icons.shield_outlined,
          title: 'No calls are connected',
          message:
              'Starting a preview may request local camera permission. Video is not transmitted; call coin charges remain fictional.',
        ),
      ],
    );
  }
}

Future<void> _confirmCall(
  BuildContext context,
  Person person,
  int rate,
  int balance,
) async {
  if (balance < rate) {
    final buy = await showConfirmDialog(
      context,
      title: 'Not enough coins',
      message:
          'You need $rate demo coins for the first minute and have $balance. Buy a sample pack?',
      confirm: 'View coin packs',
    );
    if (buy == true && context.mounted) context.go(AppRoutes.wallet);
    return;
  }
  final start = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
    ),
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Eyebrow('CALL PREVIEW · SIMULATED'),
            const SizedBox(height: 7),
            Text(
              'Call ${person.name}?',
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 13),
            AppCard(
              child: Row(
                children: [
                  ProfileAvatar(person: person, size: 48),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      '${person.name} is a fictional profile. No other person joins.',
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'First minute: $rate coins · Available: $balance coins. Later minutes are charged at the start of each minute.',
              style: const TextStyle(color: AppTokens.muted, fontSize: 12),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: OutlineButton(
                    label: 'Cancel',
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GradientButton(
                    label: 'Start preview',
                    icon: Icons.videocam,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (start == true && context.mounted) {
    context.push(AppNavigation.callPreview(person.id));
  }
}

class LoungeScreen extends ConsumerWidget {
  const LoungeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final people = ref.read(demoControllerProvider.notifier).availablePeople;
    final girl = state.role == DemoRole.girl;
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'THE VIDEO LOUNGE',
          title: girl ? 'Active boys' : 'See who you connect with.',
          subtitle: 'An introduction is more personal face-to-face.',
        ),
        if (girl)
          const StateNote(
            icon: Icons.favorite_border,
            title: 'Send interest to connect',
            message: 'Girl demo profiles cannot start calls.',
          ),
        if (!girl)
          AppCard(
            gradient: const LinearGradient(
              colors: [Color(0xFF351D61), Color(0xFF171B35)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('LOCAL CAMERA PREVIEW'),
                const SizedBox(height: 7),
                const Text(
                  'Go live',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Preview a live room using your camera. Nothing is broadcast.',
                  style: TextStyle(color: AppTokens.muted),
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
        ...people.map(
          (person) => Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: AppCard(
              child: Row(
                children: [
                  ProfileAvatar(person: person, size: 45),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      '${person.name}, ${person.age}\n${person.city} · fictional profile',
                      style: const TextStyle(height: 1.5),
                    ),
                  ),
                  if (girl)
                    TextButton(
                      onPressed: () {
                        ref
                            .read(demoControllerProvider.notifier)
                            .toggleInterest(person.id);
                        showLocalMessage(
                          context,
                          'Interest updated · demo only.',
                        );
                      },
                      child: Text(
                        state.sentInterests.contains(person.id)
                            ? 'Undo'
                            : 'Interest',
                      ),
                    )
                  else
                    const Text(
                      'Preview only',
                      style: TextStyle(color: AppTokens.dim, fontSize: 10),
                    ),
                ],
              ),
            ),
          ),
        ),
        const StateNote(
          icon: Icons.privacy_tip_outlined,
          title: 'No remote callers',
          message:
              'Camera preview is local to this device. No live broadcast or call connection exists.',
        ),
      ],
    );
  }
}

class CallPreviewScreen extends ConsumerStatefulWidget {
  const CallPreviewScreen({required this.personId, super.key});
  final int personId;
  @override
  ConsumerState<CallPreviewScreen> createState() => _CallPreviewScreenState();
}

class _CallPreviewScreenState extends ConsumerState<CallPreviewScreen> {
  CameraController? _camera;
  Timer? _clock;
  int _elapsed = 0;
  int _paidMinutes = 1;
  bool _muted = false;
  bool _cameraOff = false;
  String? _cameraMessage;
  bool _ended = false;
  Person get _person => personById(widget.personId);
  int get _rate =>
      ref.read(demoControllerProvider.notifier).callRate(widget.personId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startPreview());
  }

  Future<void> _startPreview() async {
    final notifier = ref.read(demoControllerProvider.notifier);
    if (!notifier.canCall || !notifier.chargeCallMinute(_rate)) {
      if (mounted) {
        showLocalMessage(
          context,
          'Not enough demo coins for the first minute.',
        );
        context.pop();
      }
      return;
    }
    try {
      final cameras = await availableCameras();
      final frontCameras = cameras
          .where((camera) => camera.lensDirection == CameraLensDirection.front)
          .toList();
      final selected = frontCameras.isNotEmpty
          ? frontCameras.first
          : (cameras.isNotEmpty ? cameras.first : null);
      if (selected == null) {
        setState(
          () => _cameraMessage =
              'No camera is available. This remains a local call simulation.',
        );
      } else {
        final camera = CameraController(
          selected,
          ResolutionPreset.medium,
          enableAudio: false,
          imageFormatGroup: ImageFormatGroup.jpeg,
        );
        await camera.initialize();
        if (mounted) {
          setState(() => _camera = camera);
        } else {
          await camera.dispose();
        }
      }
    } on CameraException catch (error) {
      if (mounted) {
        setState(
          () => _cameraMessage =
              error.description ??
              'Camera permission or hardware is unavailable.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _cameraMessage =
              'Camera preview is unavailable. The call simulation can still be ended.',
        );
      }
    }
    if (!mounted || _ended) return;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted || _ended) return;
    setState(() => _elapsed++);
    final needed = _elapsed ~/ 60 + 1;
    if (needed > _paidMinutes) {
      if (!ref.read(demoControllerProvider.notifier).chargeCallMinute(_rate)) {
        _end(insufficient: true);
        return;
      }
      _paidMinutes = needed;
      showLocalMessage(context, 'Next simulated minute charged: $_rate coins.');
    }
  }

  void _advanceMinute() {
    _tick();
    for (var i = 1; i < 60; i++) {
      _tick();
    }
  }

  Future<void> _end({bool insufficient = false}) async {
    if (_ended) return;
    _ended = true;
    _clock?.cancel();
    final camera = _camera;
    _camera = null;
    await camera?.dispose();
    if (!mounted) return;
    context.pop();
    if (insufficient) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showLocalMessage(
            context,
            'Call ended because the next demo minute could not be paid.',
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _camera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final coins = ref.watch(demoControllerProvider).walletCoins;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _end();
      },
      child: Scaffold(
        backgroundColor: AppTokens.background,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(_person.portrait, fit: BoxFit.cover),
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
            Positioned(
              top: MediaQuery.paddingOf(context).top + 74,
              right: 16,
              width: 112,
              height: 158,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: DecoratedBox(
                  decoration: const BoxDecoration(color: AppTokens.surface2),
                  child:
                      _camera != null &&
                          _camera!.value.isInitialized &&
                          !_cameraOff
                      ? CameraPreview(_camera!)
                      : _cameraMessage == null && !_cameraOff
                      ? const LoadingSkeleton(height: 158, radius: 0)
                      : Center(
                          child: Icon(
                            _cameraOff
                                ? Icons.videocam_off_outlined
                                : Icons.person_outline,
                            size: 34,
                            color: AppTokens.muted,
                          ),
                        ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_person.name} · Video preview',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                ),
                              ),
                              Text(
                                '${(_elapsed ~/ 60).toString().padLeft(2, '0')}:${(_elapsed % 60).toString().padLeft(2, '0')} · $_rate coins/min · Demo',
                                style: const TextStyle(
                                  color: AppTokens.muted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Chip(
                          label: Text(
                            'NOT CONNECTED',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          backgroundColor: AppTokens.surface2,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Column(
                    children: [
                      ProfileAvatar(person: _person, size: 78, border: true),
                      const SizedBox(height: 12),
                      const Text(
                        'Remote video unavailable',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Fictional demo profile · not connected',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                  const Spacer(),
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.monetization_on_outlined,
                          color: AppTokens.gold,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$coins demo coins left · $_rate/min',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => _showTopUp(context),
                          icon: const Icon(Icons.add_circle_outline),
                          tooltip: 'Add demo coins',
                        ),
                      ],
                    ),
                  ),
                  if (_cameraMessage != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _cameraMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 15),
                  const Text(
                    'Fictional demo profile · No audio or video is being transmitted.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _CallAction(
                          icon: _muted ? Icons.mic_off : Icons.mic_none,
                          label: _muted ? 'Muted' : 'Mic',
                          onTap: () => setState(() => _muted = !_muted),
                        ),
                        _CallAction(
                          icon: _cameraOff
                              ? Icons.videocam_off_outlined
                              : Icons.videocam_outlined,
                          label: _cameraOff ? 'Camera off' : 'Camera',
                          onTap: () => setState(() => _cameraOff = !_cameraOff),
                        ),
                        _CallAction(
                          icon: Icons.cameraswitch_outlined,
                          label: 'Flip',
                          onTap: _flipCamera,
                        ),
                        _CallAction(
                          icon: Icons.fast_forward,
                          label: '+1 min',
                          onTap: _advanceMinute,
                        ),
                        FloatingActionButton.small(
                          backgroundColor: AppTokens.danger,
                          onPressed: _end,
                          child: const Icon(Icons.call_end),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _flipCamera() async {
    final cameras = await availableCameras();
    if (cameras.length < 2 || _camera == null) {
      if (mounted) showLocalMessage(context, 'A second camera is unavailable.');
      return;
    }
    final current = _camera!.description;
    final other = cameras.firstWhere((item) => item.name != current.name);
    final old = _camera!;
    final next = CameraController(
      other,
      ResolutionPreset.medium,
      enableAudio: false,
    );
    try {
      await next.initialize();
      if (mounted) setState(() => _camera = next);
      await old.dispose();
    } catch (_) {
      await next.dispose();
      if (mounted) showLocalMessage(context, 'Could not switch camera.');
    }
  }

  void _showTopUp(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppTokens.surface,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Add fictional demo coins',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 9),
            const Text(
              'No purchase or payment is made.',
              style: TextStyle(color: AppTokens.muted),
            ),
            const SizedBox(height: 14),
            for (final pack in const [(100, 20.0), (300, 50.0)])
              ListTile(
                leading: const Icon(
                  Icons.monetization_on,
                  color: AppTokens.gold,
                ),
                title: Text('+${pack.$1} coins · ₹${pack.$2.toInt()} sample'),
                onTap: () {
                  ref
                      .read(demoControllerProvider.notifier)
                      .addCoins(pack.$1, pack.$2);
                  Navigator.pop(context);
                  showLocalMessage(context, '${pack.$1} demo coins added.');
                },
              ),
          ],
        ),
      ),
    ),
  );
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
      title: const Text('Live preview · demo'),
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
                        label: _off ? 'Camera on' : 'Camera off',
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

class _CallAction extends StatelessWidget {
  const _CallAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      IconButton.filledTonal(onPressed: onTap, icon: Icon(icon)),
      Text(label, style: const TextStyle(fontSize: 10, color: AppTokens.muted)),
    ],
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
