import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/support_request.dart';
import '../../../domain/entities/support_rules.dart';
import '../../../domain/usecases/get_support_thread.dart';
import '../../../domain/usecases/mark_support_request_read.dart';
import '../../../domain/usecases/send_support_message.dart';
import '../../../domain/usecases/watch_support_changes.dart';
import 'support_thread_event.dart';
import 'support_thread_state.dart';

/// One contact request's chat with the LUVZY team. Replies arrive through
/// realtime `support`, or by polling every [pollInterval] while live updates
/// are down and the page is active (as on the website).
class SupportThreadBloc extends Bloc<SupportThreadEvent, SupportThreadState> {
  SupportThreadBloc({
    required GetSupportThread getThread,
    required SendSupportMessage sendMessage,
    required MarkSupportRequestRead markRead,
    required WatchSupportChanges watchChanges,
    this.pollInterval = const Duration(seconds: 5),
  }) : _getThread = getThread,
       _sendMessage = sendMessage,
       _markRead = markRead,
       _watchChanges = watchChanges,
       super(const SupportThreadInitial()) {
    on<SupportThreadStarted>(_onStarted);
    on<SupportThreadRetried>(_onRetried);
    on<SupportThreadRefreshRequested>(_onRefresh);
    on<SupportThreadActivityChanged>(_onActivity);
    on<SupportThreadPollTicked>(_onPoll);
    on<SupportThreadMessageSubmitted>(_onSubmitted);
  }

  final GetSupportThread _getThread;
  final SendSupportMessage _sendMessage;
  final MarkSupportRequestRead _markRead;
  final WatchSupportChanges _watchChanges;
  final Duration pollInterval;

  String _reference = '';
  StreamSubscription<void>? _changes;
  Timer? _poll;
  bool _active = true;
  bool _refreshing = false;
  bool _marking = false;

  Future<void> _onStarted(
    SupportThreadStarted event,
    Emitter<SupportThreadState> emit,
  ) async {
    _reference = event.reference;
    if (!SupportRules.isReference(_reference)) {
      // A malformed address is never sent to the server.
      emit(const SupportThreadNotFound());
      return;
    }
    await _changes?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const SupportThreadRefreshRequested()),
    );
    _poll?.cancel();
    _poll = Timer.periodic(
      pollInterval,
      (_) => add(const SupportThreadPollTicked()),
    );
    await _load(emit);
  }

  Future<void> _onRetried(
    SupportThreadRetried event,
    Emitter<SupportThreadState> emit,
  ) async {
    if (state is SupportThreadFailure) await _load(emit);
  }

  Future<void> _load(Emitter<SupportThreadState> emit) async {
    emit(const SupportThreadLoading());
    try {
      final thread = await _getThread(_reference);
      emit(SupportThreadLoaded(thread));
      await _markReadIfNeeded(emit);
    } on Failure catch (failure) {
      _emitFailure(failure, emit);
    }
  }

  Future<void> _onRefresh(
    SupportThreadRefreshRequested event,
    Emitter<SupportThreadState> emit,
  ) async {
    try {
      await _refresh(emit);
    } finally {
      event.done?.complete();
    }
  }

  Future<void> _onPoll(
    SupportThreadPollTicked event,
    Emitter<SupportThreadState> emit,
  ) async {
    if (!_active || _watchChanges.isLive) return;
    await _refresh(emit);
  }

  /// Reloads quietly; a failure keeps the thread on screen (the next tick
  /// or change retries), except a 404.
  Future<void> _refresh(Emitter<SupportThreadState> emit) async {
    final current = state;
    if (current is SupportThreadFailure) return _load(emit);
    if (current is! SupportThreadLoaded || _refreshing) return;
    _refreshing = true;
    try {
      final thread = await _getThread(_reference);
      final latest = state;
      if (latest is! SupportThreadLoaded) return;
      emit(SupportThreadLoaded(thread, sending: latest.sending));
      await _markReadIfNeeded(emit);
    } on Failure catch (failure) {
      if (failure.kind == FailureKind.notFound) _emitFailure(failure, emit);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _onActivity(
    SupportThreadActivityChanged event,
    Emitter<SupportThreadState> emit,
  ) async {
    if (_active == event.active) return;
    _active = event.active;
    if (!_active || state is! SupportThreadLoaded) return;
    await _markReadIfNeeded(emit);
    if (!_watchChanges.isLive) await _refresh(emit);
  }

  Future<void> _onSubmitted(
    SupportThreadMessageSubmitted event,
    Emitter<SupportThreadState> emit,
  ) async {
    final current = state;
    final body = event.body.trim();
    if (current is! SupportThreadLoaded || current.sending || body.isEmpty) {
      return;
    }
    emit(SupportThreadLoaded(current.thread, sending: true));
    try {
      final message = await _sendMessage(_reference, body);
      final latest = state is SupportThreadLoaded
          ? (state as SupportThreadLoaded).thread
          : current.thread;
      emit(
        SupportThreadMessageSent(
          _thread(
            latest,
            // Writing on a resolved request reopens it.
            status: SupportStatus.open,
            messages: [
              for (final item in latest.messages)
                if (item.id != message.id) item,
              message,
            ],
          ),
        ),
      );
    } on Failure catch (failure) {
      final latest = state is SupportThreadLoaded
          ? (state as SupportThreadLoaded).thread
          : current.thread;
      emit(SupportThreadSendFailed(latest, failure));
    }
  }

  /// Marks the team's replies read, only while the page is active, so the
  /// team never sees a false "Seen". Best effort, as on the website.
  Future<void> _markReadIfNeeded(Emitter<SupportThreadState> emit) async {
    final current = state;
    if (!_active ||
        _marking ||
        current is! SupportThreadLoaded ||
        current.thread.unreadCount == 0) {
      return;
    }
    _marking = true;
    emit(
      SupportThreadLoaded(
        _thread(current.thread, unreadCount: 0),
        sending: current.sending,
      ),
    );
    try {
      await _markRead(_reference);
    } on Failure {
      // Best effort.
    } finally {
      _marking = false;
    }
  }

  void _emitFailure(Failure failure, Emitter<SupportThreadState> emit) {
    if (failure.kind == FailureKind.notFound) {
      _poll?.cancel();
      emit(const SupportThreadNotFound());
    } else {
      emit(SupportThreadFailure(failure));
    }
  }

  /// [base] with the given parts replaced.
  static SupportThread _thread(
    SupportThread base, {
    SupportStatus? status,
    int? unreadCount,
    List<SupportMessage>? messages,
  }) => SupportThread(
    reference: base.reference,
    subject: base.subject,
    topic: base.topic,
    status: status ?? base.status,
    unreadCount: unreadCount ?? base.unreadCount,
    createdAt: base.createdAt,
    messages: messages ?? base.messages,
  );

  @override
  Future<void> close() async {
    _poll?.cancel();
    await _changes?.cancel();
    return super.close();
  }
}
