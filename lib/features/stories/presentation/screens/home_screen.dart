import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/config/demo_config.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/navigation/app_navigation.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../calls/data/call_models.dart';
import '../../../calls/presentation/widgets/call_flow.dart';
import '../../../calls/presentation/widgets/peer_avatar.dart';
import '../../../discovery/data/discovery_models.dart';
import '../../../discovery/presentation/state/discovery_providers.dart';
import '../../../profile/domain/entities/demo_state.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../../profile/presentation/state/profile_providers.dart';
import '../../../wallet/presentation/state/wallet_providers.dart';
import '../../data/story_models.dart';
import '../../data/story_repository.dart';
import '../state/story_providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _picker = ImagePicker();
  final _storyScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _storyScroll.addListener(() {
      if (_storyScroll.hasClients && _storyScroll.position.extentAfter < 160) {
        ref.read(storiesProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _storyScroll.dispose();
    super.dispose();
  }

  void _toast(String message) => showLocalMessage(context, message);

  Future<void> _addStory() async {
    final settings = ref.read(storySettingsProvider).valueOrNull;
    if (settings != null && !settings.enabled) {
      _toast('Stories are not available right now.');
      return;
    }
    final kind = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTokens.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text('Choose a photo'),
              onTap: () => Navigator.pop(context, 'image'),
            ),
            ListTile(
              leading: const Icon(Icons.video_library_outlined),
              title: Text('Choose a video'),
              onTap: () => Navigator.pop(context, 'video'),
            ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;
    final file = kind == 'video'
        ? await _picker.pickVideo(source: ImageSource.gallery)
        : await _picker.pickImage(
            source: ImageSource.gallery,
            maxWidth: 1600,
            imageQuality: 88,
          );
    if (file == null) return;
    final bytes = await file.length();
    if (!mounted) return;
    if (kind == 'image' && bytes > DemoConfig.maximumStoryImageBytes) {
      _toast('Choose a photo under 1.5 MB.');
      return;
    }
    if (kind == 'video' && bytes > DemoConfig.maximumStoryVideoBytes) {
      _toast('Choose a video under 35 MB.');
      return;
    }
    final caption = await _askCaption();
    if (caption == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    void say(String message) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    try {
      final upload = await ApiUpload.file(
        field: 'media',
        path: file.path,
        filename: file.name,
      );
      final result = await ref
          .read(storiesProvider.notifier)
          .upload(upload, caption: caption);
      say(
        result.pendingReview
            ? 'Story submitted for review.'
            : 'Your story is live.',
      );
    } on CustomerApiException catch (error) {
      say(error.fieldErrors['media']?.first ?? error.message);
    }
  }

  Future<String?> _askCaption() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTokens.surface2,
        title: Text('Share your story'),
        content: TextField(
          controller: controller,
          maxLength: 240,
          decoration: InputDecoration(hintText: 'Add a caption (optional)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text('Share story'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  Future<void> _openViewer(List<StoryGroup> groups, int index) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      pageBuilder: (context, animation, secondaryAnimation) =>
          _StoryViewer(groups: groups, startIndex: index),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  Future<void> _onOwnStoryTap(StoriesState stories) async {
    final own = stories.ownLive;
    if (own.isEmpty) return _addStory();
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTokens.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.play_circle_outline),
              title: Text('View your story'),
              onTap: () => Navigator.pop(context, 'view'),
            ),
            ListTile(
              leading: const Icon(Icons.add_photo_alternate_outlined),
              title: Text('Add another story'),
              onTap: () => Navigator.pop(context, 'add'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'add') return _addStory();
    if (choice == 'view') {
      // Played oldest first, like everyone else's stories.
      final ordered = own.reversed.toList();
      await _openViewer([
        StoryGroup(author: ordered.first.author, stories: ordered),
      ], 0);
    }
  }

  Future<void> _toggleInterest(ActiveProfile profile) async {
    final error = await ref
        .read(activeProfilesProvider.notifier)
        .setInterest(profile.profileKey, !profile.interested);
    if (!mounted) return;
    _toast(
      error ??
          (profile.interested
              ? 'Interest withdrawn.'
              : EnglishText.instance.t('discovery.toast.interest_sent', {
                  'name': profile.name,
                })),
    );
  }

  void _connect(ActiveProfile profile) {
    final video = profile.videoEnabled;
    final rate = video ? profile.videoRate : profile.audioRate;
    startOutgoingCall(
      context,
      ref,
      type: video ? CallType.video : CallType.audio,
      target: CallTarget.profile(profile.profileKey),
      peerName: profile.name,
      peerPhoto: profile.photo,
      peerAge: profile.age,
      rate: rate,
      free: rate == null,
    );
  }

  Future<void> _togglePresence(bool online) async {
    final error = await ref.read(myProfileProvider.notifier).setOnline(online);
    if (!mounted) return;
    _toast(
      error ??
          EnglishText.instance.t(
            online ? 'home.toast.online' : 'home.toast.offline',
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(demoControllerProvider);
    final girl = demo.role == DemoRole.girl;
    final me = ref.watch(myProfileProvider).valueOrNull;
    final active = ref.watch(activeProfilesProvider);
    final stories = ref.watch(storiesProvider);
    // Watched so the settings are loaded by the time a story is added.
    ref.watch(storySettingsProvider);
    final storyData = stories.valueOrNull ?? const StoriesState();
    final groups = storyData.groups;
    final balance = ref.watch(walletBalanceProvider);
    final name = me?.name.isNotEmpty == true ? me!.name : demo.name;
    final city = me?.city.isNotEmpty == true ? me!.city : demo.city;
    final age = me?.age;
    return PageScroll(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Eyebrow('YOUR SPACE · LUVZY'),
                  const SizedBox(height: 5),
                  Text(
                    EnglishText.instance.t(
                      girl ? 'home.header.title_girl' : 'home.header.title_boy',
                    ),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'YOUR ACCOUNT',
                  style: const TextStyle(
                    fontSize: 9,
                    letterSpacing: 1.1,
                    color: AppTokens.dim,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                // The account type is fixed by the server, so this is shown
                // for reference and cannot be switched.
                SegmentedButton<DemoRole>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: DemoRole.boy, label: Text('Boy')),
                    ButtonSegment(value: DemoRole.girl, label: Text('Girl')),
                  ],
                  selected: {demo.role},
                  onSelectionChanged: null,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 22),
        _SectionIntro(
          title: EnglishText.instance.t(
            girl ? 'home.active.title_girl' : 'home.active.title_boy',
          ),
          subtitle: EnglishText.instance.t(
            girl ? 'home.active.subtitle_girl' : 'home.active.subtitle_boy',
          ),
          action: active.hasValue
              ? EnglishText.instance.t('home.active.online_count', {
                  'count': active.value!.online,
                })
              : null,
        ),
        const SizedBox(height: 10),
        active.when(
          loading: () => const LoadingSkeleton(height: 173, radius: 22),
          error: (error, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StateNote(
                icon: Icons.lock_outline,
                title: 'Members unavailable',
                message: error is CustomerApiException
                    ? error.statusCode == 403
                          ? EnglishText.instance.t(
                              'home.active.profile_incomplete',
                            )
                          : error.message
                    : 'Members who are online could not be loaded.',
              ),
              const SizedBox(height: 8),
              OutlineButton(
                label: 'Retry',
                icon: Icons.refresh,
                onPressed: () => ref.invalidate(activeProfilesProvider),
              ),
            ],
          ),
          data: (result) => result.profiles.isEmpty
              ? StateNote(
                  icon: Icons.people_outline,
                  title: 'No one is online right now',
                  message:
                      'Members who are active appear here. Check back soon.',
                )
              : SizedBox(
                  height: 173,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: result.profiles.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) => _ActiveTile(
                      profile: result.profiles[index],
                      girl: girl,
                      onInterest: () => _toggleInterest(result.profiles[index]),
                      onConnect: () => _connect(result.profiles[index]),
                    ),
                  ),
                ),
        ),
        if (!girl) ...[
          const SizedBox(height: 15),
          AppCard(
            gradient: const LinearGradient(
              colors: [Color(0xFF311C60), Color(0xFF1E1B3B), Color(0xFF27162F)],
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
                        'Ready for a random call?',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Matched live with someone online',
                        style: const TextStyle(
                          color: AppTokens.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filled(
                  onPressed: () => context.go(AppRoutes.calls),
                  icon: const Icon(Icons.video_call_outlined),
                  tooltip: 'Open random call options',
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        _SectionIntro(
          title: 'Stories',
          subtitle: 'Moments from your community.',
        ),
        const SizedBox(height: 11),
        if (stories.isLoading && stories.valueOrNull == null)
          const LoadingSkeleton(height: 100, radius: 22)
        else if (stories.hasError)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StateNote(
                icon: Icons.lock_outline,
                title: EnglishText.instance.t(
                  'stories.section.unavailable_title',
                ),
                message: stories.error is CustomerApiException
                    ? (stories.error! as CustomerApiException).message
                    : 'Stories could not be loaded.',
              ),
              const SizedBox(height: 8),
              OutlineButton(
                label: 'Retry',
                icon: Icons.refresh,
                onPressed: () => ref.invalidate(storiesProvider),
              ),
            ],
          )
        else
          SizedBox(
            height: 100,
            child: ListView(
              controller: _storyScroll,
              scrollDirection: Axis.horizontal,
              children: [
                _StoryTile(
                  name: EnglishText.instance.t(
                    storyData.ownLive.isEmpty
                        ? 'stories.tile.add'
                        : 'stories.tile.yours',
                  ),
                  own: true,
                  viewed: false,
                  authorName: name,
                  photoUrl: me?.photo,
                  uploading: storyData.uploading,
                  onTap: storyData.uploading
                      ? () {}
                      : () => _onOwnStoryTap(storyData),
                ),
                for (var i = 0; i < groups.length; i++)
                  _StoryTile(
                    name: groups[i].author.name,
                    authorName: groups[i].author.name,
                    photoUrl: groups[i].author.photo,
                    viewed: groups[i].viewed,
                    onTap: () => _openViewer(groups, i),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Text(
          storyData.feedError ??
              (groups.isEmpty
                  ? 'No stories from your community yet.'
                  : 'Stories you share may be reviewed before they appear.'),
          style: const TextStyle(color: AppTokens.dim, fontSize: 11),
        ),
        const SizedBox(height: 20),
        AppCard(
          onTap: () => context.go(AppRoutes.editProfile),
          child: Row(
            children: [
              PeerAvatar(name: name, photoUrl: me?.photo, size: 50),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      age == null ? name : '$name, $age',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      city.isEmpty
                          ? EnglishText.instance.t(
                              girl ? 'home.profile.girl' : 'home.profile.boy',
                            )
                          : EnglishText.instance.t(
                              girl
                                  ? 'home.profile.city_girl'
                                  : 'home.profile.city_boy',
                              {'city': city},
                            ),
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.edit_outlined, color: AppTokens.violet),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your posts',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Photo posts are not available yet.',
                style: const TextStyle(color: AppTokens.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (girl)
          _GirlHomeCard(
            online: me?.online ?? demo.settings['online'] == true,
            onToggle: (value) => _togglePresence(value),
          )
        else
          _BoyWalletCard(
            balance: balance,
            onTap: () => context.go(AppRoutes.wallet),
          ),
        const SizedBox(height: 12),
        AppCard(
          child: Row(
            children: [
              const Icon(Icons.donut_large, color: AppTokens.violet, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily goal',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Daily goals are not available yet.',
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Text('—', style: TextStyle(fontSize: 22)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!girl)
          AppCard(
            onTap: () => context.go(AppRoutes.lounge),
            child: Row(
              children: [
                const Icon(Icons.sensors, color: AppTokens.pink),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Go live',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Preview a live room · simulated',
                        style: const TextStyle(
                          color: AppTokens.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward, color: AppTokens.muted),
              ],
            ),
          ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your level',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              const LinearProgressIndicator(
                value: 0,
                color: AppTokens.violet,
                backgroundColor: AppTokens.surface3,
                minHeight: 7,
              ),
              const SizedBox(height: 7),
              Text(
                'Levels are not available yet.',
                style: const TextStyle(color: AppTokens.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              _QuickLink(
                label: 'Discover',
                icon: Icons.explore_outlined,
                onTap: () => context.go(AppRoutes.discover),
              ),
              _QuickLink(
                label: 'Matches',
                icon: Icons.favorite_border,
                onTap: () => context.go(AppRoutes.matches),
              ),
              _QuickLink(
                label: 'Messages',
                icon: Icons.chat_bubble_outline,
                onTap: () => context.go(AppRoutes.chats),
              ),
              if (!girl)
                _QuickLink(
                  label: 'Buy coins',
                  icon: Icons.monetization_on_outlined,
                  onTap: () => context.go(AppRoutes.wallet),
                ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        StateNote(
          icon: Icons.info_outline,
          title: 'Your account activity',
          message:
              'Profiles, calls, chats, stories and earnings are live. Goals, levels and photo posts are not available yet.',
        ),
      ],
    );
  }
}

class _ActiveTile extends StatelessWidget {
  const _ActiveTile({
    required this.profile,
    required this.girl,
    required this.onInterest,
    required this.onConnect,
  });
  final ActiveProfile profile;
  final bool girl;
  final VoidCallback onInterest;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final id = profile.id;
    final canCall = profile.videoEnabled || profile.audioEnabled;
    final rate = profile.videoEnabled ? profile.videoRate : profile.audioRate;
    return SizedBox(
      width: 134,
      child: AppCard(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            InkWell(
              onTap: id == null
                  ? null
                  : () => context.push(AppNavigation.profile(id)),
              child: Stack(
                children: [
                  PeerAvatar(
                    name: profile.name,
                    photoUrl: profile.photo,
                    size: 67,
                  ),
                  const PositionedDirectional(
                    end: 2,
                    bottom: 2,
                    child: CircleAvatar(
                      radius: 6,
                      backgroundColor: AppTokens.good,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Text(
              profile.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
            Text(
              girl
                  ? 'Online now'
                  : canCall
                  ? (rate == null
                        ? 'Free · online'
                        : EnglishText.instance.t(
                            'home.active.rate_per_minute',
                            {'rate': rate},
                          ))
                  : 'Online now',
              style: const TextStyle(color: AppTokens.muted, fontSize: 10),
            ),
            const Spacer(),
            if (girl)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onInterest,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 31),
                    foregroundColor: AppTokens.pink,
                    side: const BorderSide(color: AppTokens.line),
                  ),
                  child: Text(
                    profile.interested
                        ? EnglishText.instance.t(
                            'discovery.profile.undo_interest',
                          )
                        : EnglishText.instance.t(
                            'discovery.profile.send_interest',
                          ),
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: canCall ? onConnect : null,
                  icon: const Icon(Icons.videocam_outlined, size: 14),
                  label: Text('Connect', style: const TextStyle(fontSize: 10)),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 31),
                    foregroundColor: AppTokens.violet,
                    side: const BorderSide(color: AppTokens.line),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StoryTile extends StatelessWidget {
  const _StoryTile({
    required this.name,
    required this.authorName,
    required this.onTap,
    required this.viewed,
    this.photoUrl,
    this.own = false,
    this.uploading = false,
  });
  final String name;
  final String authorName;
  final String? photoUrl;
  final VoidCallback onTap;
  final bool viewed;
  final bool own;
  final bool uploading;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 78,
    child: InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: viewed ? null : AppTokens.gradient,
              color: viewed ? AppTokens.surface3 : null,
            ),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppTokens.background,
              ),
              child: ClipOval(
                child: uploading
                    ? const Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : PeerAvatar(
                        name: authorName,
                        photoUrl: photoUrl,
                        size: 54,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: AppTokens.muted),
          ),
        ],
      ),
    ),
  );
}

class _StoryViewer extends ConsumerStatefulWidget {
  const _StoryViewer({required this.groups, required this.startIndex});
  final List<StoryGroup> groups;
  final int startIndex;
  @override
  ConsumerState<_StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends ConsumerState<_StoryViewer> {
  late int _groupIndex;
  late List<Story> _stories;
  int _frame = 0;
  double _progress = 0;
  bool _paused = false;
  bool _comments = false;
  bool _modal = false;
  Timer? _timer;
  VideoPlayerController? _video;
  Map<String, String> _headers = const {};

  StoryGroup get _group => widget.groups[_groupIndex];
  Story get _storyBase => _stories[_frame];

  /// The story with the reaction and counts the provider currently holds.
  Story get _story {
    final data = ref.read(storiesProvider).valueOrNull;
    if (data != null) {
      for (final story in [...data.mine, ...data.feed]) {
        if (story.id == _storyBase.id) return story;
      }
    }
    return _storyBase;
  }

  @override
  void initState() {
    super.initState();
    _groupIndex = widget.startIndex;
    _stories = [..._group.stories];
    ref.read(customerApiProvider).authHeaders().then((headers) {
      if (!mounted) return;
      setState(() => _headers = headers);
      _showStory();
    });
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _video?.dispose();
    super.dispose();
  }

  Map<String, String> _headersFor(String url) =>
      ref.read(customerApiProvider).authHeadersFor(url, _headers);

  Future<void> _showStory() async {
    final old = _video;
    _video = null;
    unawaited(old?.dispose());
    final story = _storyBase;
    ref.read(storiesProvider.notifier).markViewed(story);
    if (!story.isVideo) {
      if (mounted) setState(() {});
      return;
    }
    final video = VideoPlayerController.networkUrl(
      Uri.parse(story.mediaUrl),
      httpHeaders: _headersFor(story.mediaUrl),
    );
    _video = video;
    try {
      await video.initialize();
      if (!mounted || _video != video) return;
      await video.setLooping(false);
      await video.play();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted && _video == video) {
        showLocalMessage(context, 'This video could not be played.');
      }
    }
  }

  bool get _videoLoading =>
      _storyBase.isVideo && _video?.value.isInitialized != true;

  double get _seconds {
    final video = _video;
    if (_storyBase.isVideo && video?.value.isInitialized == true) {
      return video!.value.duration.inMilliseconds.clamp(1000, 60000) / 1000;
    }
    return 6.5;
  }

  void _startTimer() {
    _timer?.cancel();
    _progress = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 65), (timer) {
      if (!mounted || _paused || _comments || _modal || _videoLoading) return;
      setState(() => _progress += .065 / _seconds);
      if (_progress >= 1) _next();
    });
  }

  void _goTo({required int group, required int frame}) {
    setState(() {
      _groupIndex = group;
      _stories = [...widget.groups[group].stories];
      _frame = frame;
      _comments = false;
    });
    _startTimer();
    _showStory();
  }

  void _next() {
    if (_frame + 1 < _stories.length) {
      setState(() => _frame++);
      _startTimer();
      _showStory();
    } else if (_groupIndex + 1 < widget.groups.length) {
      _goTo(group: _groupIndex + 1, frame: 0);
    } else {
      Navigator.pop(context);
    }
  }

  void _previous() {
    if (_frame > 0) {
      setState(() => _frame--);
      _startTimer();
      _showStory();
    } else if (_groupIndex > 0) {
      final previous = widget.groups[_groupIndex - 1].stories;
      _goTo(group: _groupIndex - 1, frame: previous.length - 1);
    }
  }

  String _ago(DateTime? at) {
    final l10n = EnglishText.instance;
    if (at == null) return 'Today';
    final diff = DateTime.now().difference(at);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) {
      return l10n.t('stories.viewer.minutes_ago', {'minutes': diff.inMinutes});
    }
    if (diff.inHours < 24) {
      return l10n.t('stories.viewer.hours_ago', {'hours': diff.inHours});
    }
    return l10n.t('stories.viewer.days_ago', {'days': diff.inDays});
  }

  String _statusLine(Story story) => switch (story.status) {
    StoryStatus.pending => EnglishText.instance.t(
      'stories.viewer.status_pending',
    ),
    StoryStatus.rejected => EnglishText.instance.t(
      'stories.viewer.status_rejected',
    ),
    StoryStatus.expired => EnglishText.instance.t(
      'stories.viewer.status_expired',
    ),
    _ =>
      story.publishedAt == null
          ? 'Live'
          : EnglishText.instance.t('stories.viewer.status_live_ago', {
              'ago': _ago(story.publishedAt),
            }),
  };

  Future<void> _react(Story story, String emoji) async {
    final removing = story.reaction == emoji;
    final error = await ref
        .read(storiesProvider.notifier)
        .react(story, removing ? null : emoji);
    if (!mounted) return;
    showLocalMessage(
      context,
      error ??
          EnglishText.instance.t(
            removing
                ? 'stories.viewer.reaction_removed'
                : 'stories.viewer.reaction_sent',
          ),
    );
  }

  Future<void> _delete(Story story) async {
    setState(() => _modal = true);
    final yes = await showConfirmDialog(
      context,
      title: 'Delete this story?',
      message: 'It will be removed for everyone. This cannot be undone.',
      confirm: 'Delete story',
    );
    if (!mounted) return;
    setState(() => _modal = false);
    if (yes != true) return;
    final error = await ref.read(storiesProvider.notifier).delete(story);
    if (!mounted) return;
    if (error != null) {
      showLocalMessage(context, error);
      return;
    }
    showLocalMessage(context, 'Your story was deleted.');
    if (_stories.length <= 1) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _stories.removeAt(_frame);
      if (_frame >= _stories.length) _frame = _stories.length - 1;
    });
    _startTimer();
    _showStory();
  }

  Future<void> _report(Story story) async {
    setState(() => _modal = true);
    final category = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTokens.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'Report this story',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
            ),
            for (final option in storyReportCategories)
              ListTile(
                leading: const Icon(Icons.flag_outlined, color: AppTokens.gold),
                title: Text(EnglishText.instance.t(option.$2)),
                onTap: () => Navigator.pop(context, option.$1),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _modal = false);
    if (category == null) return;
    try {
      final message = await ref
          .read(storyRepositoryProvider)
          .report(story.id, category);
      if (mounted) showLocalMessage(context, message);
    } on CustomerApiException catch (error) {
      if (mounted) showLocalMessage(context, error.message);
    }
  }

  Widget _media(Story story) {
    final error = Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Text(
          'This story could not be loaded.',
          style: TextStyle(color: Colors.white.withValues(alpha: .7)),
        ),
      ),
    );
    if (story.isVideo) {
      final video = _video;
      if (video?.value.isInitialized == true) {
        return FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: video!.value.size.width,
            height: video.value.size.height,
            child: VideoPlayer(video),
          ),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }
    return Image.network(
      story.mediaUrl,
      headers: _headersFor(story.mediaUrl),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => error,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const Center(child: CircularProgressIndicator()),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(storiesProvider);
    final story = _story;
    final own = story.isMine;
    final settings =
        ref.watch(storySettingsProvider).valueOrNull ?? const StorySettings();
    final caption = story.caption ?? '';
    return Scaffold(
      backgroundColor: AppTokens.background,
      body: GestureDetector(
        onLongPressStart: (_) => setState(() => _paused = true),
        onLongPressEnd: (_) => setState(() => _paused = false),
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity < -180) _next();
          if (velocity > 180) _previous();
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: 0,
              top: 80,
              bottom: 80,
              width: MediaQuery.sizeOf(context).width * .32,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _previous,
              ),
            ),
            Positioned(
              right: 0,
              top: 80,
              bottom: 80,
              width: MediaQuery.sizeOf(context).width * .68,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _next,
              ),
            ),
            if (_headers.isNotEmpty || !story.isVideo) _media(story),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [Color(0xCC090B18), Colors.transparent],
                ),
              ),
            ),
            const Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 330,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0xEE090B18), Colors.transparent],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 9, 13, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: LinearProgressIndicator(
                              value: _progress.clamp(0, 1),
                              minHeight: 3,
                              color: Colors.white,
                              backgroundColor: Colors.white30,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton(
                          onPressed: () => setState(() => _paused = !_paused),
                          icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
                          tooltip: EnglishText.instance.t(
                            _paused
                                ? 'stories.viewer.resume'
                                : 'stories.viewer.pause',
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                          tooltip: EnglishText.instance.t(
                            'stories.viewer.close',
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        PeerAvatar(
                          name: story.author.name,
                          photoUrl: story.author.photo,
                          size: 36,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            own
                                ? EnglishText.instance.t(
                                    'stories.viewer.own_line',
                                    {'status': _statusLine(story)},
                                  )
                                : EnglishText.instance
                                      .t('stories.viewer.author_line', {
                                        'name': story.author.name,
                                        'ago': _ago(story.publishedAt),
                                      }),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (!own) ...[
                          IconButton(
                            onPressed: () => _report(story),
                            icon: const Icon(Icons.flag_outlined),
                            tooltip: EnglishText.instance.t(
                              'stories.viewer.report_tooltip',
                            ),
                          ),
                          if (settings.commentsEnabled)
                            IconButton(
                              onPressed: () =>
                                  setState(() => _comments = !_comments),
                              icon: const Icon(Icons.chat_bubble_outline),
                              tooltip: EnglishText.instance.t(
                                'stories.viewer.comments_tooltip',
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          own
                              ? EnglishText.instance.t(
                                  'stories.viewer.own_label',
                                )
                              : (story.author.city ?? '').toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFFE2B9FF),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                          ),
                        ),
                        if (caption.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            caption,
                            style: const TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                        ],
                        if (own) ...[
                          const SizedBox(height: 8),
                          Text(
                            EnglishText.instance.t('stories.viewer.stats', {
                              'views': story.viewCount,
                              'reactions': story.reactionCount,
                              'comments': story.commentCount,
                            }),
                            style: const TextStyle(
                              color: AppTokens.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                      ],
                    ),
                  ),
                  if (!own && settings.reactionsEnabled)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final emoji in storyReactions)
                            IconButton(
                              onPressed: () => _react(story, emoji),
                              tooltip: EnglishText.instance.t(
                                'stories.viewer.react_tooltip',
                                {'emoji': emoji},
                              ),
                              icon: Text(
                                story.reaction == emoji ? '$emoji✓' : emoji,
                                style: const TextStyle(fontSize: 25),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (own)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
                      child: OutlinedButton.icon(
                        onPressed: () => _delete(story),
                        icon: const Icon(Icons.delete_outline),
                        label: Text('Delete story'),
                      ),
                    ),
                ],
              ),
            ),
            if (_comments && !own)
              Align(
                alignment: Alignment.bottomCenter,
                child: _StoryComments(
                  storyId: story.id,
                  onClose: () => setState(() => _comments = false),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 72,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text: EnglishText.instance.t(
                          'stories.viewer.share_text',
                          {'name': story.author.name},
                        ),
                      ),
                    );
                    if (!context.mounted) return;
                    showLocalMessage(context, 'Story description copied.');
                  },
                  icon: const Icon(Icons.share_outlined),
                  tooltip: EnglishText.instance.t(
                    'stories.viewer.share_tooltip',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryComments extends ConsumerStatefulWidget {
  const _StoryComments({required this.storyId, required this.onClose});
  final int storyId;
  final VoidCallback onClose;
  @override
  ConsumerState<_StoryComments> createState() => _StoryCommentsState();
}

class _StoryCommentsState extends ConsumerState<_StoryComments> {
  final _controller = TextEditingController();
  StoryComment? _replyTo;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  StoryCommentsController get _comments =>
      ref.read(storyCommentsProvider(widget.storyId).notifier);

  Future<void> _send() async {
    final text = _controller.text;
    final error = await _comments.post(text, parentId: _replyTo?.id);
    if (!mounted) return;
    if (error != null) {
      showLocalMessage(context, error);
      return;
    }
    if (text.trim().isNotEmpty) {
      _controller.clear();
      setState(() => _replyTo = null);
    }
  }

  Future<void> _delete(StoryComment comment) async {
    final error = await _comments.delete(comment);
    if (mounted && error != null) showLocalMessage(context, error);
  }

  String _ago(DateTime? at) {
    if (at == null) return '';
    final l10n = EnglishText.instance;
    final diff = DateTime.now().difference(at);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) {
      return l10n.t('stories.comments.ago_minutes', {
        'minutes': diff.inMinutes,
      });
    }
    if (diff.inHours < 24) {
      return l10n.t('stories.comments.ago_hours', {'hours': diff.inHours});
    }
    return l10n.t('stories.comments.ago_days', {'days': diff.inDays});
  }

  Widget _tile(StoryComment comment, {bool reply = false}) => ListTile(
    contentPadding: EdgeInsetsDirectional.only(start: reply ? 36 : 0),
    leading: CircleAvatar(
      radius: 16,
      child: Text(
        comment.authorName.isEmpty ? 'L' : comment.authorName[0].toUpperCase(),
      ),
    ),
    title: Text(comment.body, style: const TextStyle(fontSize: 13)),
    subtitle: Text(
      '${comment.authorName} · ${_ago(comment.createdAt)}',
      style: const TextStyle(fontSize: 10, color: AppTokens.dim),
    ),
    trailing: Wrap(
      children: [
        if (!reply)
          IconButton(
            onPressed: () => setState(() => _replyTo = comment),
            icon: const Icon(Icons.reply, size: 18),
            tooltip: 'Reply',
          ),
        if (comment.canDelete)
          IconButton(
            onPressed: () => _delete(comment),
            icon: const Icon(Icons.delete_outline, size: 18),
            tooltip: 'Delete comment',
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(storyCommentsProvider(widget.storyId));
    return Container(
      height: MediaQuery.sizeOf(context).height * .48,
      decoration: const BoxDecoration(
        color: AppTokens.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      padding: EdgeInsets.fromLTRB(
        18,
        16,
        18,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppTokens.dim,
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Comments',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
              IconButton(
                onPressed: widget.onClose,
                icon: const Icon(Icons.close),
                tooltip: 'Close comments',
              ),
            ],
          ),
          Expanded(
            child: state.loading
                ? const Center(child: CircularProgressIndicator())
                : state.error != null && state.items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          state.error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppTokens.muted),
                        ),
                        TextButton(
                          onPressed: _comments.load,
                          child: Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : state.items.isEmpty
                ? Center(
                    child: Text(
                      'No comments yet. Be the first to say something kind.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 12,
                      ),
                    ),
                  )
                : ListView(
                    children: [
                      for (final comment in state.items) ...[
                        _tile(comment),
                        if (comment.replyCount > 0 &&
                            !state.replies.containsKey(comment.id))
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 36,
                            ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton(
                                onPressed: () =>
                                    _comments.loadReplies(comment.id),
                                child: Text(
                                  EnglishText.instance.t(
                                    'stories.comments.view_replies',
                                    {'count': comment.replyCount},
                                  ),
                                ),
                              ),
                            ),
                          ),
                        for (final reply
                            in state.replies[comment.id] ??
                                const <StoryComment>[])
                          _tile(reply, reply: true),
                      ],
                      if (state.hasMore)
                        TextButton(
                          onPressed: state.loadingMore
                              ? null
                              : _comments.loadMore,
                          child: Text(
                            state.loadingMore
                                ? 'Loading…'
                                : EnglishText.instance.t(
                                    'stories.comments.load_more',
                                  ),
                          ),
                        ),
                    ],
                  ),
          ),
          if (_replyTo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      EnglishText.instance.t('stories.comments.replying_to', {
                        'name': _replyTo!.authorName,
                      }),
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _replyTo = null),
                    icon: const Icon(Icons.close, size: 16),
                    tooltip: EnglishText.instance.t(
                      'stories.comments.cancel_reply',
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  maxLength: 240,
                  decoration: InputDecoration(
                    hintText: EnglishText.instance.t(
                      _replyTo == null
                          ? 'stories.comments.hint'
                          : 'stories.comments.reply_hint',
                    ),
                    counterText: '',
                  ),
                ),
              ),
              IconButton(
                onPressed: state.posting ? null : _send,
                icon: const Icon(Icons.send_rounded, color: AppTokens.violet),
                tooltip: 'Send',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionIntro extends StatelessWidget {
  const _SectionIntro({
    required this.title,
    required this.subtitle,
    this.action,
  });
  final String title;
  final String subtitle;
  final String? action;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: AppTokens.muted),
            ),
          ],
        ),
      ),
      if (action != null)
        Text(
          action!,
          style: const TextStyle(
            fontSize: 9,
            letterSpacing: .9,
            color: AppTokens.violet,
            fontWeight: FontWeight.w800,
          ),
        ),
    ],
  );
}

class _BoyWalletCard extends StatelessWidget {
  const _BoyWalletCard({required this.balance, required this.onTap});
  final int? balance;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    gradient: const LinearGradient(
      colors: [Color(0xFF33205E), Color(0xFF1A2140)],
    ),
    child: Row(
      children: [
        const Icon(Icons.star_rounded, color: AppTokens.gold, size: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your coin balance',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                EnglishText.instance.t('home.balance.subtitle', {
                  'balance': balance ?? '—',
                }),
                style: const TextStyle(color: AppTokens.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        const Icon(Icons.arrow_forward, color: AppTokens.muted),
      ],
    ),
  );
}

class _GirlHomeCard extends StatelessWidget {
  const _GirlHomeCard({required this.online, required this.onToggle});
  final bool online;
  final ValueChanged<bool> onToggle;
  @override
  Widget build(BuildContext context) => AppCard(
    child: Row(
      children: [
        Icon(
          Icons.circle,
          size: 12,
          color: online ? AppTokens.good : AppTokens.dim,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                EnglishText.instance.t(
                  online ? 'home.presence.online' : 'home.presence.offline',
                ),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                'Members can call you while you appear online.',
                style: const TextStyle(color: AppTokens.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        Switch(value: online, onChanged: onToggle),
      ],
    ),
  );
}

class _QuickLink extends StatelessWidget {
  const _QuickLink({
    required this.label,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ActionChip(
    avatar: Icon(icon, size: 17, color: AppTokens.violet),
    label: Text(label),
    onPressed: onTap,
    backgroundColor: AppTokens.surface2,
    side: const BorderSide(color: AppTokens.line),
  );
}
