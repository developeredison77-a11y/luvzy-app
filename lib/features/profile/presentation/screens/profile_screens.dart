import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../state/demo_controller.dart';

class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final controller = ref.read(demoControllerProvider.notifier);
    return PageScroll(
      children: [
        const PageHeading(
          eyebrow: 'YOUR OWN SPACE',
          title: 'My profile',
          subtitle: 'Your data stays in this local prototype.',
        ),
        AppCard(
          gradient: const LinearGradient(
            colors: [Color(0xFF372064), Color(0xFF1B1C38)],
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 31,
                backgroundColor: AppTokens.surface3,
                child: Text(
                  state.name.isEmpty ? 'L' : state.name[0].toUpperCase(),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                      ),
                    ),
                    Text(
                      '${state.age} years · ${state.city}',
                      style: const TextStyle(color: AppTokens.muted),
                    ),
                    Text(
                      '${state.role.name.toUpperCase()} DEMO ACCOUNT',
                      style: const TextStyle(
                        color: AppTokens.violet,
                        fontSize: 9,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => context.go(AppRoutes.editProfile),
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit profile',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('A LITTLE ABOUT YOU'),
              const SizedBox(height: 7),
              Text(
                state.bio.isEmpty
                    ? 'Tell people what makes you, you.'
                    : state.bio,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: state.interests
                    .map(
                      (interest) => Chip(
                        label: Text(interest),
                        side: const BorderSide(color: AppTokens.line),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        _ProfileLink(
          icon: Icons.favorite_border,
          title: 'Your likes',
          subtitle: '${state.likes.length} sample profiles',
          onTap: () => context.go(AppRoutes.likes),
        ),
        _ProfileLink(
          icon: Icons.favorite,
          title: 'Your matches',
          subtitle: '${state.matches.length} simulated matches',
          onTap: () => context.go(AppRoutes.matches),
        ),
        _ProfileLink(
          icon: Icons.settings_outlined,
          title: 'Settings',
          subtitle: 'Preferences and availability',
          onTap: () => context.go(AppRoutes.settings),
        ),
        _ProfileLink(
          icon: Icons.shield_outlined,
          title: 'Safety center',
          subtitle: 'Privacy, reporting and blocking',
          onTap: () => context.go(AppRoutes.safety),
        ),
        _ProfileLink(
          icon: Icons.help_outline,
          title: 'Help & FAQ',
          subtitle: 'About this demo',
          onTap: () => context.go(AppRoutes.help),
        ),
        const SizedBox(height: 13),
        OutlineButton(
          label: 'Sign out',
          icon: Icons.logout,
          onPressed: () async {
            final yes = await showConfirmDialog(
              context,
              title: 'Sign out of this demo?',
              message:
                  'Sign in again with your LUVZY account email and password.',
              confirm: 'Sign out',
            );
            if (yes == true) {
              try {
                await ref.read(customerApiProvider).logout();
              } on CustomerApiException catch (error) {
                if (context.mounted) showLocalMessage(context, error.message);
              }
              controller.signOut();
              ref.invalidate(notificationInboxProvider);
              if (context.mounted) context.go(AppRoutes.welcome);
            }
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final yes = await showConfirmDialog(
              context,
              title: 'Delete local demo data?',
              message:
                  'This clears your profile, likes, matches, messages, settings and balances from this app. It cannot be undone.',
              confirm: 'Clear demo data',
            );
            if (yes == true) {
              await controller.clearLocalData();
              if (context.mounted) context.go(AppRoutes.welcome);
            }
          },
          icon: const Icon(Icons.delete_outline),
          label: const Text('Delete local demo data'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTokens.danger,
            side: const BorderSide(color: AppTokens.danger),
          ),
        ),
        const SizedBox(height: 12),
        const StateNote(
          icon: Icons.lock_outline,
          title: 'Local-only profile',
          message:
              'No account is created on a server. Saved profile and chat data are stored in app preferences.',
        ),
      ],
    );
  }
}

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _name;
  late final TextEditingController _city;
  late final TextEditingController _bio;
  late Set<String> _interests;
  static const _choices = [
    'Travel',
    'Coffee',
    'Music',
    'Art',
    'Food',
    'Books',
    'Fitness',
  ];
  @override
  void initState() {
    super.initState();
    final state = ref.read(demoControllerProvider);
    _name = TextEditingController(text: state.name);
    _city = TextEditingController(text: state.city);
    _bio = TextEditingController(text: state.bio);
    _interests = {...state.interests};
  }

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _bio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageScroll(
    children: [
      TextButton.icon(
        onPressed: () => context.go(AppRoutes.profile),
        icon: const Icon(Icons.arrow_back),
        label: const Text('My profile'),
        style: TextButton.styleFrom(
          alignment: Alignment.centerLeft,
          foregroundColor: AppTokens.muted,
        ),
      ),
      const PageHeading(
        eyebrow: 'PERSONAL DETAILS',
        title: 'Edit profile',
        subtitle: 'Tell people a little about yourself.',
      ),
      TextFormField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Name *'),
      ),
      const SizedBox(height: 11),
      TextFormField(
        controller: _city,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'City *'),
      ),
      const SizedBox(height: 11),
      TextFormField(
        controller: _bio,
        maxLength: 230,
        maxLines: 4,
        decoration: const InputDecoration(labelText: 'Short introduction'),
      ),
      const SizedBox(height: 12),
      const Text('Interests', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 7,
        runSpacing: 5,
        children: _choices
            .map(
              (item) => FilterChip(
                label: Text(item),
                selected: _interests.contains(item),
                onSelected: (value) => setState(
                  () => value ? _interests.add(item) : _interests.remove(item),
                ),
              ),
            )
            .toList(),
      ),
      const SizedBox(height: 22),
      GradientButton(
        label: 'Save changes',
        icon: Icons.check,
        onPressed: () {
          final nameError = validateNameValue(_name.text);
          final city = _city.text.trim();
          if (nameError != null ||
              city.length < 2 ||
              !RegExp(r'\p{L}', unicode: true).hasMatch(city)) {
            showLocalMessage(context, nameError ?? 'Enter a valid city name.');
            return;
          }
          ref
              .read(demoControllerProvider.notifier)
              .saveProfile(
                name: _name.text,
                city: city,
                bio: _bio.text,
                interests: _interests.toList(),
              );
          context.go(AppRoutes.profile);
          showLocalMessage(context, 'Profile updated in this demo.');
        },
      ),
    ],
  );
}

class _ProfileLink extends StatelessWidget {
  const _ProfileLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: AppTokens.violet),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppTokens.muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppTokens.dim),
        ],
      ),
    ),
  );
}
