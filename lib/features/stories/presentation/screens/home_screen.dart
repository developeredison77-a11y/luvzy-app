import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/config/demo_config.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../discovery/domain/entities/person.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../../profile/domain/entities/demo_state.dart';
import '../../data/datasources/local_story_data_source.dart';
import '../../data/datasources/local_home_data_source.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _picker = ImagePicker();
  final Set<int> _viewed = {};
  final Map<int, String> _reactions = {};
  String? _myStory;
  bool _myStoryIsVideo = false;
  final List<XFile> _posts = [];
  final Set<int> _hiddenSamplePosts = {};

  Future<void> _addStory() async {
    final kind = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTokens.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Choose a photo'),
              onTap: () => Navigator.pop(context, 'image'),
            ),
            ListTile(
              leading: const Icon(Icons.video_library_outlined),
              title: const Text('Choose a video'),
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
    if (kind == 'image' &&
        bytes > DemoConfig.maximumStoryImageBytes &&
        mounted) {
      showLocalMessage(context, 'Choose a photo under 1.5 MB.');
      return;
    }
    if (kind == 'video' &&
        bytes > DemoConfig.maximumStoryVideoBytes &&
        mounted) {
      showLocalMessage(context, 'Choose a video under 35 MB.');
      return;
    }
    if (mounted) {
      setState(() {
        _myStory = file.path;
        _myStoryIsVideo = kind == 'video';
      });
    }
  }

  Future<void> _addPost() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 88,
    );
    if (file == null) return;
    if (await file.length() > 5 * 1024 * 1024) {
      if (mounted) showLocalMessage(context, 'Choose a photo under 5 MB.');
      return;
    }
    if (mounted) setState(() => _posts.add(file));
  }

  Future<void> _openPost({int? sample, XFile? userPost, int? index}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 17, 18, 25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Photo post · demo only',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(17),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: userPost != null
                      ? Image.file(File(userPost.path), fit: BoxFit.cover)
                      : Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Color(sampleHomePosts[sample!].$2),
                                Color(sampleHomePosts[sample].$3),
                              ],
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.image_outlined,
                              size: 50,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 9),
              Text(
                userPost != null
                    ? 'Your photo is saved only for this session.'
                    : '${sampleHomePosts[sample!].$1} sample likes · fictional post.',
                style: const TextStyle(color: AppTokens.muted, fontSize: 12),
              ),
              TextButton.icon(
                onPressed: () {
                  if (userPost != null) {
                    setState(() => _posts.removeAt(index!));
                  } else {
                    setState(() => _hiddenSamplePosts.add(sample!));
                  }
                  Navigator.pop(sheetContext);
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove from preview'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openStory(List<Person> people, int index) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      pageBuilder: (context, animation, secondaryAnimation) => _StoryViewer(
        people: people,
        startIndex: index,
        myStoryPath: _myStory,
        myStoryIsVideo: _myStoryIsVideo,
        viewed: _viewed,
        reactions: _reactions,
        onReaction: (id, reaction) => setState(
          () => _reactions[id] = _reactions[id] == reaction ? '' : reaction,
        ),
        onRemoveStory: () => setState(() {
          _myStory = null;
          _myStoryIsVideo = false;
        }),
      ),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(demoControllerProvider);
    final controller = ref.read(demoControllerProvider.notifier);
    final people = controller.availablePeople;
    final girl = state.role == DemoRole.girl;
    return PageScroll(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('YOUR SPACE · LUVZY'),
                  const SizedBox(height: 5),
                  Text(
                    girl ? 'Find your connection' : 'Call & connect',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text(
                  'DEMO ACCOUNT',
                  style: TextStyle(
                    fontSize: 9,
                    letterSpacing: 1.1,
                    color: AppTokens.dim,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                SegmentedButton<DemoRole>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: DemoRole.boy, label: Text('Boy')),
                    ButtonSegment(value: DemoRole.girl, label: Text('Girl')),
                  ],
                  selected: {state.role},
                  onSelectionChanged: (value) =>
                      controller.setRole(value.first),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 22),
        _SectionIntro(
          title: girl ? 'Active boys' : 'Active users',
          subtitle: girl
              ? 'Meet boys who are active and send your interest.'
              : 'Discover people and start a video introduction.',
          action: '${people.length} online',
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 173,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: people.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final person = people[index];
              return SizedBox(
                width: 134,
                child: AppCard(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    children: [
                      InkWell(
                        onTap: () => context.push('/profile/${person.id}'),
                        child: Stack(
                          children: [
                            ProfileAvatar(person: person, size: 67),
                            const Positioned(
                              right: 2,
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
                        '${person.name}, ${person.age}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        person.city,
                        style: const TextStyle(
                          color: AppTokens.muted,
                          fontSize: 10,
                        ),
                      ),
                      const Spacer(),
                      if (girl)
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () {
                              controller.toggleInterest(person.id);
                              showLocalMessage(
                                context,
                                state.sentInterests.contains(person.id)
                                    ? 'Interest withdrawn · demo only.'
                                    : 'Interest sent · demo only.',
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 31),
                              foregroundColor: AppTokens.pink,
                              side: const BorderSide(color: AppTokens.line),
                            ),
                            child: Text(
                              state.sentInterests.contains(person.id)
                                  ? 'Undo interest'
                                  : 'Send interest',
                              style: const TextStyle(fontSize: 10),
                            ),
                          ),
                        )
                      else
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => context.go(AppRoutes.calls),
                            icon: const Icon(Icons.videocam_outlined, size: 14),
                            label: const Text(
                              'Connect',
                              style: TextStyle(fontSize: 10),
                            ),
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
            },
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
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow('MEET SOMEONE NEW'),
                      SizedBox(height: 5),
                      Text(
                        'Ready for a random call?',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'A fictional match · preview only',
                        style: TextStyle(color: AppTokens.muted, fontSize: 12),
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
          action: 'FICTIONAL',
        ),
        const SizedBox(height: 11),
        SizedBox(
          height: 100,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _StoryTile(
                name: _myStory == null ? 'Add story' : 'Your story',
                own: true,
                viewed: false,
                person: people.first,
                imagePath: _myStory,
                onTap: () =>
                    _myStory == null ? _addStory() : _openStory(people, -1),
              ),
              ...people.asMap().entries.map(
                (entry) => _StoryTile(
                  name: entry.value.name,
                  person: entry.value,
                  viewed: _viewed.contains(entry.value.id),
                  onTap: () => _openStory(people, entry.key),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Your story, reactions and comments stay in this local demo.',
          style: TextStyle(color: AppTokens.dim, fontSize: 11),
        ),
        const SizedBox(height: 20),
        AppCard(
          onTap: () => context.go(AppRoutes.editProfile),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: AppTokens.surface3,
                child: Text(
                  state.name.isEmpty ? 'L' : state.name[0].toUpperCase(),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${state.name}, ${state.age}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${state.city} · ${state.role.name} demo profile',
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
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Your posts',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${sampleHomePosts.length - _hiddenSamplePosts.length + _posts.length} posts',
                    style: const TextStyle(
                      color: AppTokens.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final tile = (constraints.maxWidth - 16) / 3;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < sampleHomePosts.length; i++)
                        if (!_hiddenSamplePosts.contains(i))
                          GestureDetector(
                            onTap: () => _openPost(sample: i),
                            child: Container(
                              width: tile,
                              height: tile,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(sampleHomePosts[i].$2),
                                    Color(sampleHomePosts[i].$3),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Align(
                                alignment: Alignment.bottomRight,
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Text(
                                    '♥ ${sampleHomePosts[i].$1}',
                                    style: const TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      for (final entry in _posts.asMap().entries)
                        GestureDetector(
                          onTap: () => _openPost(
                            userPost: entry.value,
                            index: entry.key,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: tile,
                              height: tile,
                              child: Image.file(
                                File(entry.value.path),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      GestureDetector(
                        onTap: _addPost,
                        child: Container(
                          width: tile,
                          height: tile,
                          decoration: BoxDecoration(
                            color: AppTokens.surface2,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTokens.line),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add, color: AppTokens.violet),
                              Text(
                                'Add post',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppTokens.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (girl)
          _GirlHomeCard(
            online: state.settings['online'] == true,
            onToggle: () {
              controller.toggleSetting('online');
              showLocalMessage(context, 'Availability updated · demo only.');
            },
          )
        else
          _BoyEarningsCard(onTap: () => context.go(AppRoutes.earnings)),
        const SizedBox(height: 12),
        AppCard(
          child: Row(
            children: [
              const Icon(Icons.donut_large, color: AppTokens.violet, size: 30),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily goal · sample progress',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${SampleHomeMetrics.dailyTalkMinutes} of ${SampleHomeMetrics.dailyTalkTarget} min · ${SampleHomeMetrics.streakDays}-day sample streak',
                      style: TextStyle(color: AppTokens.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text(
                '${SampleHomeMetrics.dailyGoalPercent}%',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!girl)
          AppCard(
            onTap: () => context.go(AppRoutes.lounge),
            child: const Row(
              children: [
                Icon(Icons.sensors, color: AppTokens.pink),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Go live',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Preview a live room · simulated',
                        style: TextStyle(color: AppTokens.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward, color: AppTokens.muted),
              ],
            ),
          ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your level · sample',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value:
                    SampleHomeMetrics.experiencePoints /
                    SampleHomeMetrics.nextLevelPoints,
                color: AppTokens.violet,
                backgroundColor: AppTokens.surface3,
                minHeight: 7,
              ),
              const SizedBox(height: 7),
              Text(
                'Lv ${SampleHomeMetrics.level} · ${SampleHomeMetrics.experiencePoints} / ${SampleHomeMetrics.nextLevelPoints} XP · Illustrative progression only.',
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
        const StateNote(
          icon: Icons.info_outline,
          title: 'Fictional account activity',
          message:
              'Profiles, calls, ratings, goals and earnings shown here are samples. No live broadcast, payment or payout is active.',
        ),
      ],
    );
  }
}

class _StoryTile extends StatelessWidget {
  const _StoryTile({
    required this.name,
    required this.person,
    required this.onTap,
    required this.viewed,
    this.own = false,
    this.imagePath,
  });
  final String name;
  final Person person;
  final VoidCallback onTap;
  final bool viewed;
  final bool own;
  final String? imagePath;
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
                child: imagePath != null
                    ? Image.file(
                        File(imagePath!),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.play_circle_outline),
                      )
                    : own
                    ? Center(
                        child: Text(
                          person.initial,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    : ProfileAvatar(person: person, size: 54),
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

class _StoryViewer extends StatefulWidget {
  const _StoryViewer({
    required this.people,
    required this.startIndex,
    required this.myStoryPath,
    required this.myStoryIsVideo,
    required this.viewed,
    required this.reactions,
    required this.onReaction,
    required this.onRemoveStory,
  });
  final List<Person> people;
  final int startIndex;
  final String? myStoryPath;
  final bool myStoryIsVideo;
  final Set<int> viewed;
  final Map<int, String> reactions;
  final void Function(int id, String reaction) onReaction;
  final VoidCallback onRemoveStory;
  @override
  State<_StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<_StoryViewer> {
  late int _personIndex;
  int _frame = 0;
  double _progress = 0;
  bool _paused = false;
  bool _comments = false;
  Timer? _timer;
  final _comment = TextEditingController();
  VideoPlayerController? _video;
  final List<String> _commentsList = [...sampleStoryComments];
  final Set<int> _likedComments = {};
  static const _reactions = ['💜', '😍', '👏', '🔥', '✨', '😂'];

  bool get _own => _personIndex < 0;
  Person get _person =>
      _own ? widget.people.first : widget.people[_personIndex];
  (String, String, String) get _story => storyFixtures[_person.id - 1][_frame];

  @override
  void initState() {
    super.initState();
    _personIndex = widget.startIndex;
    _startTimer();
    if (!_own) widget.viewed.add(_person.id);
    if (_own && widget.myStoryIsVideo && widget.myStoryPath != null) {
      _loadVideo();
    }
  }

  Future<void> _loadVideo() async {
    final video = VideoPlayerController.file(File(widget.myStoryPath!));
    _video = video;
    try {
      await video.initialize();
      await video.setLooping(false);
      await video.play();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        showLocalMessage(
          context,
          'This video could not be previewed on this device.',
        );
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _comment.dispose();
    _video?.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _progress = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 65), (timer) {
      if (!mounted || _paused || _comments) return;
      setState(
        () => _progress += .065 / (_own && widget.myStoryIsVideo ? 10 : 6.5),
      );
      if (_progress >= 1) _next();
    });
  }

  void _next() {
    if (_own) {
      Navigator.pop(context);
      return;
    }
    if (_frame < 1) {
      setState(() => _frame++);
      _startTimer();
      return;
    }
    if (_personIndex + 1 < widget.people.length) {
      setState(() {
        _personIndex++;
        _frame = 0;
        widget.viewed.add(_person.id);
      });
      _startTimer();
    } else {
      Navigator.pop(context);
    }
  }

  void _previous() {
    if (_frame > 0) {
      setState(() => _frame--);
      _startTimer();
    } else if (!_own && _personIndex > 0) {
      setState(() {
        _personIndex--;
        _frame = 1;
      });
      _startTimer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = _own ? ('', 'Sharing a moment 💜', 'YOUR STORY') : _story;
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
            if (_own &&
                widget.myStoryIsVideo &&
                _video?.value.isInitialized == true)
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _video!.value.size.width,
                  height: _video!.value.size.height,
                  child: VideoPlayer(_video!),
                ),
              )
            else if (_own &&
                widget.myStoryPath != null &&
                !widget.myStoryIsVideo)
              Image.file(File(widget.myStoryPath!), fit: BoxFit.cover)
            else if (!_own)
              Image.asset('assets/images/${story.$1}.jpg', fit: BoxFit.cover),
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
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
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
                        _own
                            ? CircleAvatar(
                                backgroundColor: AppTokens.violet,
                                child: Text(_person.initial),
                              )
                            : ProfileAvatar(person: _person, size: 36),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            _own
                                ? 'Your story · only visible in this demo'
                                : '${_person.name} · Today · sample story',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (!_own)
                          IconButton(
                            onPressed: () =>
                                setState(() => _comments = !_comments),
                            icon: const Icon(Icons.chat_bubble_outline),
                          ),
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
                          story.$3,
                          style: const TextStyle(
                            color: Color(0xFFE2B9FF),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          story.$2,
                          style: const TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 22),
                      ],
                    ),
                  ),
                  if (!_own)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final emoji in _reactions)
                            IconButton(
                              onPressed: () {
                                widget.onReaction(_person.id, emoji);
                                setState(() {});
                                showLocalMessage(
                                  context,
                                  'Reaction added · demo only.',
                                );
                              },
                              tooltip: 'React $emoji',
                              icon: Text(
                                widget.reactions[_person.id] == emoji
                                    ? '$emoji✓'
                                    : emoji,
                                style: const TextStyle(fontSize: 25),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (_own)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
                      child: OutlinedButton.icon(
                        onPressed: () {
                          widget.onRemoveStory();
                          showLocalMessage(
                            context,
                            'Your story was removed from this demo.',
                          );
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete story'),
                      ),
                    ),
                ],
              ),
            ),
            if (_comments && !_own)
              Align(
                alignment: Alignment.bottomCenter,
                child: _StoryComments(
                  comments: _commentsList,
                  liked: _likedComments,
                  controller: _comment,
                  onLike: (index) => setState(
                    () => _likedComments.contains(index)
                        ? _likedComments.remove(index)
                        : _likedComments.add(index),
                  ),
                  onReply: (index) {
                    _comment.text = 'Reply to sample comment ${index + 1}: ';
                  },
                  onSend: () {
                    final value = _comment.text.trim();
                    if (value.isNotEmpty) {
                      setState(() {
                        _commentsList.add(value);
                        _comment.clear();
                      });
                    }
                  },
                  onClose: () => setState(() => _comments = false),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 72,
              child: Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text:
                            '${_person.name} shared a moment on LUVZY · demo only',
                      ),
                    );
                    if (!context.mounted) return;
                    showLocalMessage(
                      context,
                      'Story description copied · demo only.',
                    );
                  },
                  icon: const Icon(Icons.share_outlined),
                  tooltip: 'Copy sample share text',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryComments extends StatelessWidget {
  const _StoryComments({
    required this.comments,
    required this.liked,
    required this.controller,
    required this.onLike,
    required this.onReply,
    required this.onSend,
    required this.onClose,
  });
  final List<String> comments;
  final Set<int> liked;
  final TextEditingController controller;
  final void Function(int index) onLike;
  final void Function(int index) onReply;
  final VoidCallback onSend;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) => Container(
    height: MediaQuery.sizeOf(context).height * .48,
    decoration: const BoxDecoration(
      color: AppTokens.surface,
      borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
    ),
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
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
            const Expanded(
              child: Text(
                'Comments · local demo',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
            ),
            IconButton(onPressed: onClose, icon: const Icon(Icons.close)),
          ],
        ),
        Expanded(
          child: ListView(
            children: [
              for (var index = 0; index < comments.length; index++)
                ListTile(
                  leading: const CircleAvatar(radius: 16, child: Text('L')),
                  title: Text(
                    comments[index],
                    style: const TextStyle(fontSize: 13),
                  ),
                  trailing: Wrap(
                    spacing: 0,
                    children: [
                      IconButton(
                        onPressed: () => onLike(index),
                        icon: Icon(
                          liked.contains(index)
                              ? Icons.favorite
                              : Icons.favorite_border,
                          color: liked.contains(index)
                              ? AppTokens.pink
                              : AppTokens.dim,
                          size: 18,
                        ),
                      ),
                      IconButton(
                        onPressed: () => onReply(index),
                        icon: const Icon(Icons.reply, size: 18),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                maxLength: 240,
                decoration: const InputDecoration(
                  hintText: 'Add a thoughtful comment…',
                  counterText: '',
                ),
              ),
            ),
            IconButton(
              onPressed: onSend,
              icon: const Icon(Icons.send_rounded, color: AppTokens.violet),
            ),
          ],
        ),
      ],
    ),
  );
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

class _BoyEarningsCard extends StatelessWidget {
  const _BoyEarningsCard({required this.onTap});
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
              const Text(
                "Today's demo earnings",
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                '${SampleHomeMetrics.dailyRewardCoins} non-redeemable coins · View rewards',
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
  final VoidCallback onToggle;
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
                online ? 'You appear online' : 'You are offline',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const Text(
                'Real incoming calls require a connected service.',
                style: TextStyle(color: AppTokens.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        Switch(value: online, onChanged: (_) => onToggle()),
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
