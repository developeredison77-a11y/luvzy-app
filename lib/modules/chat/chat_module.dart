import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/composition/session_hooks.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../wallet/domain/usecases/get_wallet_summary.dart';
import 'chats/presentation/bloc/chats_bloc.dart';
import 'chats/presentation/bloc/chats_event.dart';
import 'chats/presentation/pages/chats_page.dart';
import 'data/datasources/chat_remote_data_source.dart';
import 'data/repositories/chat_repository_impl.dart';
import 'domain/repositories/chat_repository.dart';
import 'domain/usecases/block_chat.dart';
import 'domain/usecases/get_chat_unread_count.dart';
import 'domain/usecases/get_conversation.dart';
import 'domain/usecases/get_conversations.dart';
import 'domain/usecases/get_messages.dart';
import 'domain/usecases/mark_conversation_read.dart';
import 'domain/usecases/open_conversation.dart';
import 'domain/usecases/purchase_chat_extension.dart';
import 'domain/usecases/report_chat_activity.dart';
import 'domain/usecases/send_message.dart';
import 'domain/usecases/unblock_chat.dart';
import 'domain/usecases/watch_chat_activity.dart';
import 'domain/usecases/watch_chat_changes.dart';
import 'thread/presentation/bloc/thread_bloc.dart';
import 'thread/presentation/bloc/thread_event.dart';
import 'thread/presentation/open_chat.dart';
import 'thread/presentation/pages/thread_page.dart';

/// Chat module: the conversations list (shell tab) and the thread page
/// (message sending, paid message packages, messages-only blocks).
///
/// For other modules: `openChatWith(context, participantId: …)` opens a
/// chat (route [AppRoutes.thread] with `extra`); the use cases
/// [OpenConversation], [GetChatUnreadCount], [WatchChatChanges] and
/// [WatchChatActivity] are registered here.
class ChatModule extends AppModule {
  const ChatModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => ChatRemoteDataSource(sl()))
      ..registerLazySingleton<ChatRepository>(
        () => ChatRepositoryImpl(remote: sl(), realtime: sl()),
        dispose: (repository) async {
          if (repository is ChatRepositoryImpl) await repository.dispose();
        },
      )
      ..registerLazySingleton(() => GetConversations(sl()))
      ..registerLazySingleton(() => OpenConversation(sl()))
      ..registerLazySingleton(() => GetConversation(sl()))
      ..registerLazySingleton(() => GetMessages(sl()))
      ..registerLazySingleton(() => SendMessage(sl()))
      ..registerLazySingleton(() => MarkConversationRead(sl()))
      ..registerLazySingleton(() => PurchaseChatExtension(sl()))
      ..registerLazySingleton(() => BlockChat(sl()))
      ..registerLazySingleton(() => UnblockChat(sl()))
      ..registerLazySingleton(() => GetChatUnreadCount(sl()))
      ..registerLazySingleton(() => WatchChatChanges(sl()))
      ..registerLazySingleton(() => WatchChatActivity(sl()))
      ..registerLazySingleton(() => ReportChatActivity(sl()))
      ..registerFactory(
        () => ChatsBloc(
          getConversations: sl(),
          watchChanges: sl(),
          watchActivity: sl(),
        ),
      )
      ..registerFactory(
        () => ThreadBloc(
          getConversation: sl(),
          openConversation: sl(),
          getMessages: sl(),
          sendMessage: sl(),
          markRead: sl(),
          purchaseExtension: sl(),
          blockChat: sl(),
          unblockChat: sl(),
          watchChanges: sl(),
          reportActivity: sl(),
        ),
      );
  }

  /// The thread is full screen (keyboard, no bottom navigation).
  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.thread,
      builder: (context, state) {
        final args = ThreadRouteArgs.from(
          pathId: state.pathParameters[AppRoutes.idParam],
          extra: state.extra,
        );
        return BlocProvider(
          create: (_) => sl<ThreadBloc>()
            ..add(
              ThreadStarted(
                conversationId: args.conversationId,
                participantId: args.participantId,
              ),
            ),
          child: ThreadPage(
            seed: ThreadSeed(name: args.name, photoUrl: args.photoUrl),
            liveBalance: () async => (await sl<GetWalletSummary>()()).balance,
          ),
        );
      },
    ),
  ];

  // A new session never joins a request the previous member started (its end
  // hook may still be queued behind other modules).
  @override
  Future<void> onSessionStarted(SessionContext session) async =>
      _endRepositorySession();

  @override
  Future<void> onSessionEnded() async {
    // Unsent drafts never outlive the session that typed them.
    ThreadDrafts.clear();
    _endRepositorySession();
  }

  void _endRepositorySession() {
    final repository = sl<ChatRepository>();
    if (repository is ChatRepositoryImpl) repository.sessionEnded();
  }

  @override
  List<RouteBase> shellRoutes() => [
    GoRoute(
      path: AppRoutes.chats,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<ChatsBloc>()..add(const ChatsStarted()),
        child: const ChatsPage(),
      ),
    ),
  ];
}
