import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/support/data/datasources/support_remote_data_source.dart';
import 'package:luvzy_app/modules/support/data/repositories/support_repository_impl.dart';
import 'package:luvzy_app/modules/support/domain/repositories/support_repository.dart';
import 'package:luvzy_app/modules/support/domain/usecases/create_support_request.dart';
import 'package:luvzy_app/modules/support/domain/usecases/get_faq.dart';
import 'package:luvzy_app/modules/support/domain/usecases/get_support_requests.dart';
import 'package:luvzy_app/modules/support/domain/usecases/get_support_thread.dart';
import 'package:luvzy_app/modules/support/domain/usecases/mark_support_request_read.dart';
import 'package:luvzy_app/modules/support/domain/usecases/send_support_message.dart';
import 'package:luvzy_app/modules/support/domain/usecases/watch_support_changes.dart';
import 'package:luvzy_app/modules/support/help/presentation/bloc/help_bloc.dart';
import 'package:luvzy_app/modules/support/new_request/presentation/bloc/new_support_request_bloc.dart';
import 'package:luvzy_app/modules/support/requests/presentation/bloc/support_requests_bloc.dart';
import 'package:luvzy_app/modules/support/thread/presentation/bloc/support_thread_bloc.dart';

import 'module_test_kit.dart';

/// The support module wired over [kit]'s fake API and realtime hub.
class SupportKit {
  SupportKit(this.kit)
    : repository = SupportRepositoryImpl(
        SupportRemoteDataSource(kit.api),
        kit.hub,
        kit.socket,
      );

  final ModuleTestKit kit;
  final SupportRepository repository;

  MediaAuth get mediaAuth => MediaAuth(kit.api);

  HelpBloc helpBloc() => HelpBloc(getFaq: GetFaq(repository));

  SupportRequestsBloc requestsBloc() => SupportRequestsBloc(
    getRequests: GetSupportRequests(repository),
    watchChanges: WatchSupportChanges(repository),
  );

  NewSupportRequestBloc newRequestBloc() =>
      NewSupportRequestBloc(createRequest: CreateSupportRequest(repository));

  SupportThreadBloc threadBloc({
    Duration pollInterval = const Duration(seconds: 5),
  }) => SupportThreadBloc(
    getThread: GetSupportThread(repository),
    sendMessage: SendSupportMessage(repository),
    markRead: MarkSupportRequestRead(repository),
    watchChanges: WatchSupportChanges(repository),
    pollInterval: pollInterval,
  );
}

const testReference = 'SR-7K3Q9M2A';

Map<String, Object?> faqJson() => {
  'data': {
    'categories': [
      {'id': 'account', 'label': 'Account & login', 'description': 'OTPs'},
      {'id': 'safety', 'label': 'Privacy & safety', 'description': 'Blocks'},
    ],
    'faqs': [
      {
        'id': 'faq-01',
        'category': 'account',
        'question': 'Who can use LUVZY?',
        'answer': 'Adults aged 18 or older.',
        'links': ['terms-of-service', 'unknown-page'],
      },
      {
        'id': 'faq-34',
        'category': 'safety',
        'question': 'How do I report someone?',
        'answer': 'Open their profile and choose Report.',
      },
      {'id': 'broken', 'category': 'safety'},
    ],
  },
  'meta': {'document': 'faq', 'locale': 'en', 'host_terms': null},
};

Map<String, Object?> requestJson(
  String reference,
  String subject, {
  String status = 'open',
  bool replied = false,
  int unread = 0,
  String? topic = 'account',
}) => {
  'reference': reference,
  'subject': subject,
  'topic': topic,
  'status': status,
  'unread_count': unread,
  'replied': replied,
  'last_message': 'Last words',
  'last_message_at': '2026-11-19T06:30:00+00:00',
  'created_at': '2026-11-18T06:30:00+00:00',
};

Map<String, Object?> messageJson(int id, String body, {bool mine = true}) => {
  'id': id,
  'mine': mine,
  'sender': mine ? 'you' : 'LUVZY Support',
  'body': body,
  'created_at': '2026-11-19T06:30:00+00:00',
  'read_at': null,
};

Map<String, Object?> threadJson({
  String reference = testReference,
  String subject = 'Coins missing',
  String status = 'open',
  int unread = 0,
  List<Map<String, Object?>>? messages,
}) => {
  'data': {
    'reference': reference,
    'subject': subject,
    'topic': 'coins',
    'status': status,
    'unread_count': unread,
    'created_at': '2026-11-18T06:30:00+00:00',
    'messages':
        messages ??
        [
          messageJson(1, 'My coins did not arrive.'),
          messageJson(2, 'We are checking.', mine: false),
        ],
  },
};
