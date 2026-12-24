import 'package:equatable/equatable.dart';

import '../../../domain/entities/app_block.dart';

sealed class AppStatusState extends Equatable {
  const AppStatusState();

  @override
  List<Object?> get props => [];
}

/// Nothing read yet (or every read failed): the app is not blocked.
final class AppStatusInitial extends AppStatusState {
  const AppStatusInitial();
}

/// Nothing to do.
final class AppStatusClear extends AppStatusState {
  const AppStatusClear();
}

/// A newer version exists and the member has not postponed it.
/// [storeFailures] counts failed attempts to open the store.
final class AppStatusOptionalUpdate extends AppStatusState {
  const AppStatusOptionalUpdate({required this.block, this.storeFailures = 0});

  final AppBlockOptionalUpdate block;
  final int storeFailures;

  @override
  List<Object?> get props => [block, storeFailures];
}

/// A maintenance, migration or forced-update block. While a call is in
/// progress it is [deferred]: nothing is shown or redirected until the call
/// ends.
final class AppStatusBlocked extends AppStatusState {
  const AppStatusBlocked({
    required this.block,
    required this.deferred,
    this.storeFailures = 0,
  });

  /// [AppBlockMaintenance], [AppBlockMigration] or [AppBlockForcedUpdate].
  final AppBlock block;
  final bool deferred;
  final int storeFailures;

  @override
  List<Object?> get props => [block, deferred, storeFailures];
}
