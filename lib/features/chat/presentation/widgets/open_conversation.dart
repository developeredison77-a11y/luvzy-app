import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/navigation/app_navigation.dart';
import '../state/chat_providers.dart';

/// Opens (creating it if needed) the chat with a member and shows the thread.
/// The server's reason is shown when the chat is not allowed, for example
/// when the host has no active messaging plan.
Future<void> openConversationWith(
  BuildContext context,
  WidgetRef ref,
  int participantId,
) async {
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final id = await ref.read(openConversationProvider)(participantId);
    router.go(AppNavigation.conversation(id));
  } catch (error) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(chatErrorMessage(error))));
  }
}
