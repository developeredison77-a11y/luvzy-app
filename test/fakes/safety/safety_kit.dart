import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/safety/block/presentation/bloc/block_member_bloc.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_bloc.dart';
import 'package:luvzy_app/modules/safety/data/datasources/safety_remote_data_source.dart';
import 'package:luvzy_app/modules/safety/data/repositories/safety_repository_impl.dart';
import 'package:luvzy_app/modules/safety/delete_account/presentation/bloc/delete_account_bloc.dart';
import 'package:luvzy_app/modules/safety/domain/repositories/safety_repository.dart';
import 'package:luvzy_app/modules/safety/domain/usecases/block_member.dart';
import 'package:luvzy_app/modules/safety/domain/usecases/close_account.dart';
import 'package:luvzy_app/modules/safety/domain/usecases/get_blocked_members.dart';
import 'package:luvzy_app/modules/safety/domain/usecases/report_member.dart';
import 'package:luvzy_app/modules/safety/domain/usecases/unblock_member.dart';
import 'package:luvzy_app/modules/safety/domain/usecases/watch_safety_changes.dart';
import 'package:luvzy_app/modules/safety/report/presentation/bloc/report_member_bloc.dart';

import '../support/module_test_kit.dart';

/// Records the account-closed notice the session owner would receive.
class RecordingAccountClosedHandler implements AccountClosedHandler {
  final notices = <String?>[];
  bool fail = false;

  @override
  Future<void> accountClosed(String? serverMessage) async {
    notices.add(serverMessage);
    if (fail) throw StateError('session owner failed');
  }
}

/// The safety module wired over [kit]'s fake API and realtime hub.
class SafetyKit {
  SafetyKit(this.kit, {AccountClosedHandler? onClosed})
    : repository = SafetyRepositoryImpl(
        SafetyRemoteDataSource(kit.api),
        kit.hub,
      ) {
    closeAccount = CloseAccount(repository, onClosed: onClosed);
  }

  final ModuleTestKit kit;
  final SafetyRepository repository;
  late final CloseAccount closeAccount;

  MediaAuth get mediaAuth => MediaAuth(kit.api);

  BlockedBloc blockedBloc() => BlockedBloc(
    getBlockedMembers: GetBlockedMembers(repository),
    unblockMember: UnblockMember(repository),
    watchSafetyChanges: WatchSafetyChanges(repository),
  );

  ReportMemberBloc reportBloc() =>
      ReportMemberBloc(reportMember: ReportMember(repository));

  BlockMemberBloc blockBloc() =>
      BlockMemberBloc(blockMember: BlockMember(repository));

  DeleteAccountBloc deleteAccountBloc() =>
      DeleteAccountBloc(closeAccount: closeAccount);
}

Map<String, Object?> blockedJson(
  int id,
  String name, {
  int? age = 27,
  String? scope,
}) => {
  'id': id,
  'name': name,
  'age': age,
  'photo': null,
  if (scope != null) 'scope': scope,
  'blocked_at': '2026-11-19T06:30:00.000000Z',
};

Map<String, Object?> blockedPageJson(
  List<Map<String, Object?>> items, {
  int page = 1,
  int last = 1,
  int? total,
}) => {
  'data': items,
  'meta': {
    'current_page': page,
    'last_page': last,
    'per_page': 20,
    'total': total ?? items.length,
  },
};

List<Map<String, Object?>> blockedRange(int from, int to) => [
  for (var id = from; id <= to; id++) blockedJson(id, 'Member $id'),
];
