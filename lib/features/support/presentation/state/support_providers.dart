import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/customer_api.dart';
import '../../../session/session_controller.dart';
import '../../data/support_models.dart';
import '../../data/support_repository.dart';

const Object _keep = Object();

/// How often an open request checks for replies (the website polls every 5 s
/// while its realtime connection is down).
final supportPollIntervalProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 5),
);

const _tooManyAttempts =
    'Too many attempts. Please wait a moment and try again.';

/// The text for a failed support request: a rate limit in plain words, then
/// the server's field message for [field], then its general message.
String supportErrorMessage(Object error, {String? field, String? fallback}) {
  if (error is! CustomerApiException) {
    return fallback ?? 'Something went wrong. Please try again.';
  }
  if (error.statusCode == 429) return _tooManyAttempts;
  final messages = field == null ? null : error.fieldErrors[field];
  if (messages != null && messages.isNotEmpty) return messages.first;
  return error.message.isNotEmpty ? error.message : (fallback ?? '');
}

// ---------------------------------------------------------------- list ----

enum SupportFilter { all, open, resolved }

@immutable
class SupportListState {
  const SupportListState({
    this.items,
    this.loading = true,
    this.error,
    this.filter = SupportFilter.all,
  });

  /// Null until the first load succeeds.
  final List<SupportRequestSummary>? items;
  final bool loading;
  final String? error;
  final SupportFilter filter;

  int count(SupportFilter filter) => switch (filter) {
    SupportFilter.all => items?.length ?? 0,
    SupportFilter.open => items?.where((i) => !i.isResolved).length ?? 0,
    SupportFilter.resolved => items?.where((i) => i.isResolved).length ?? 0,
  };

  List<SupportRequestSummary> get shown => (items ?? const [])
      .where(
        (item) => switch (filter) {
          SupportFilter.all => true,
          SupportFilter.open => !item.isResolved,
          SupportFilter.resolved => item.isResolved,
        },
      )
      .toList(growable: false);

  SupportListState copyWith({
    Object? items = _keep,
    bool? loading,
    Object? error = _keep,
    SupportFilter? filter,
  }) => SupportListState(
    items: identical(items, _keep)
        ? this.items
        : items as List<SupportRequestSummary>?,
    loading: loading ?? this.loading,
    error: identical(error, _keep) ? this.error : error as String?,
    filter: filter ?? this.filter,
  );
}

final supportRequestsProvider =
    NotifierProvider.autoDispose<SupportRequestsController, SupportListState>(
      SupportRequestsController.new,
    );

class SupportRequestsController extends AutoDisposeNotifier<SupportListState> {
  int _generation = 0;
  bool _disposed = false;

  @override
  SupportListState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    ref.watch(
      sessionControllerProvider.select((session) => session.isAuthenticated),
    );
    unawaited(Future<void>.microtask(refresh));
    return const SupportListState();
  }

  /// Reloads the list. A failure keeps the requests already on screen.
  Future<void> refresh() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, error: null);
    try {
      final items = await ref.read(supportRepositoryProvider).requests();
      if (_disposed || generation != _generation) return;
      state = state.copyWith(items: items, loading: false);
    } catch (error) {
      if (_disposed || generation != _generation) return;
      state = state.copyWith(
        loading: false,
        error: supportErrorMessage(
          error,
          fallback: 'Your requests could not be loaded.',
        ),
      );
    }
  }

  void setFilter(SupportFilter filter) =>
      state = state.copyWith(filter: filter);

  /// The member read [reference]'s replies on its own screen.
  void markReadLocally(String reference) {
    final items = state.items;
    if (items == null) return;
    state = state.copyWith(
      items: [
        for (final item in items)
          item.reference == reference ? item.copyWith(unreadCount: 0) : item,
      ],
    );
  }
}

// ---------------------------------------------------------------- form ----

@immutable
class SupportFormState {
  const SupportFormState({
    this.submitting = false,
    this.subjectError,
    this.messageError,
    this.formError,
  });
  final bool submitting;
  final String? subjectError;
  final String? messageError;

  /// A problem that is not about one field (topic, rate limit, connection).
  final String? formError;

  SupportFormState copyWith({
    bool? submitting,
    Object? subjectError = _keep,
    Object? messageError = _keep,
    Object? formError = _keep,
  }) => SupportFormState(
    submitting: submitting ?? this.submitting,
    subjectError: identical(subjectError, _keep)
        ? this.subjectError
        : subjectError as String?,
    messageError: identical(messageError, _keep)
        ? this.messageError
        : messageError as String?,
    formError: identical(formError, _keep)
        ? this.formError
        : formError as String?,
  );
}

final supportFormProvider =
    NotifierProvider.autoDispose<SupportFormController, SupportFormState>(
      SupportFormController.new,
    );

class SupportFormController extends AutoDisposeNotifier<SupportFormState> {
  bool _disposed = false;

  @override
  SupportFormState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return const SupportFormState();
  }

  /// Re-checks one field as the member types (after it was first checked).
  void validate({
    required String subject,
    required String message,
    bool subjectField = true,
    bool messageField = true,
  }) {
    final errors = validateSupportRequest(subject, message);
    state = state.copyWith(
      subjectError: subjectField ? errors.subject : state.subjectError,
      messageError: messageField ? errors.message : state.messageError,
    );
  }

  /// Sends the request. Returns the new thread, or null when the form shows
  /// why it was not sent.
  Future<SupportThread?> submit({
    required String topic,
    required String subject,
    required String message,
  }) async {
    if (state.submitting) return null;
    final errors = validateSupportRequest(subject, message);
    state = state.copyWith(
      subjectError: errors.subject,
      messageError: errors.message,
      formError: null,
    );
    if (errors.subject != null || errors.message != null) return null;
    state = state.copyWith(submitting: true);
    try {
      final thread = await ref
          .read(supportRepositoryProvider)
          .create(topic: topic, subject: subject, message: message);
      if (!_disposed) state = const SupportFormState();
      return thread;
    } on CustomerApiException catch (error) {
      if (_disposed) return null;
      if (error.statusCode == 422) {
        final subjectError = error.fieldErrors['subject']?.firstOrNull;
        final messageError = error.fieldErrors['message']?.firstOrNull;
        state = state.copyWith(
          submitting: false,
          subjectError: subjectError,
          messageError: messageError,
          formError: subjectError == null && messageError == null
              ? error.fieldErrors['topic']?.firstOrNull ??
                    (error.message.isNotEmpty
                        ? error.message
                        : 'Please check the form and try again.')
              : null,
        );
      } else {
        state = state.copyWith(
          submitting: false,
          formError: supportErrorMessage(
            error,
            fallback: 'Your request could not be sent. Please try again.',
          ),
        );
      }
      return null;
    }
  }
}

// -------------------------------------------------------------- thread ----

@immutable
class SupportThreadState {
  const SupportThreadState({
    this.thread,
    this.loading = true,
    this.error,
    this.notFound = false,
    this.sending = false,
    this.sendError,
    this.version = 0,
  });
  final SupportThread? thread;
  final bool loading;
  final String? error;

  /// The reference is malformed, or the server does not know it for this
  /// member (404). It is not asked for again.
  final bool notFound;
  final bool sending;
  final String? sendError;

  /// Bumped when messages are appended so the screen can scroll.
  final int version;

  SupportThreadState copyWith({
    Object? thread = _keep,
    bool? loading,
    Object? error = _keep,
    bool? notFound,
    bool? sending,
    Object? sendError = _keep,
    int? version,
  }) => SupportThreadState(
    thread: identical(thread, _keep) ? this.thread : thread as SupportThread?,
    loading: loading ?? this.loading,
    error: identical(error, _keep) ? this.error : error as String?,
    notFound: notFound ?? this.notFound,
    sending: sending ?? this.sending,
    sendError: identical(sendError, _keep)
        ? this.sendError
        : sendError as String?,
    version: version ?? this.version,
  );
}

const supportNotFoundMessage = 'This request was not found.';

final supportThreadProvider = NotifierProvider.autoDispose
    .family<SupportThreadController, SupportThreadState, String>(
      SupportThreadController.new,
    );

class SupportThreadController
    extends AutoDisposeFamilyNotifier<SupportThreadState, String> {
  Timer? _timer;
  bool _active = false;
  bool _polling = false;
  bool _disposed = false;
  bool _marking = false;

  SupportRepository get _repo => ref.read(supportRepositoryProvider);

  @override
  SupportThreadState build(String arg) {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    if (!isSupportReference(arg)) {
      // A malformed address is never sent to the server.
      return const SupportThreadState(
        loading: false,
        notFound: true,
        error: supportNotFoundMessage,
      );
    }
    unawaited(Future<void>.microtask(load));
    return const SupportThreadState();
  }

  /// Shows a thread the app already has (the request just created).
  void seed(SupportThread thread) {
    if (state.thread != null || thread.reference != arg) return;
    state = state.copyWith(
      thread: thread,
      loading: false,
      error: null,
      version: state.version + 1,
    );
  }

  Future<void> load() async {
    if (state.notFound) return;
    state = state.copyWith(loading: true, error: null);
    try {
      final thread = await _repo.thread(arg);
      if (_disposed) return;
      state = state.copyWith(
        thread: thread,
        loading: false,
        version: state.version + 1,
      );
      unawaited(_markRead());
    } catch (error) {
      if (_disposed) return;
      final missing = error is CustomerApiException && error.statusCode == 404;
      state = state.copyWith(
        loading: false,
        notFound: missing,
        error: missing
            ? supportNotFoundMessage
            : supportErrorMessage(
                error,
                fallback: 'This request could not be loaded.',
              ),
      );
    }
  }

  /// Starts or pauses checking for replies. The screen calls this with true
  /// while it is visible and the app is in the foreground.
  void setActive(bool active) {
    if (_active == active) return;
    _active = active;
    _timer?.cancel();
    _timer = null;
    if (!active || state.notFound) return;
    _timer = Timer.periodic(
      ref.read(supportPollIntervalProvider),
      (_) => unawaited(poll()),
    );
    if (state.thread != null) {
      unawaited(_markRead());
      if (!state.loading) unawaited(poll());
    }
  }

  Future<void> poll() async {
    if (_polling || _disposed || state.loading || state.notFound) return;
    if (state.thread == null) return;
    _polling = true;
    try {
      final thread = await _repo.thread(arg);
      if (_disposed) return;
      final grew = thread.messages.length != state.thread?.messages.length;
      state = state.copyWith(
        thread: thread,
        version: grew ? state.version + 1 : null,
      );
      unawaited(_markRead());
    } on CustomerApiException catch (error) {
      if (_disposed) return;
      if (error.statusCode == 404) {
        _timer?.cancel();
        state = state.copyWith(notFound: true, error: supportNotFoundMessage);
      }
      // Otherwise polling is best effort; the next tick retries.
    } finally {
      _polling = false;
    }
  }

  /// Marks the team's replies as read, only while the screen is visible, so
  /// the team never sees a false "Seen".
  Future<void> _markRead() async {
    final thread = state.thread;
    if (!_active || _marking || thread == null || thread.unreadCount == 0) {
      return;
    }
    _marking = true;
    state = state.copyWith(thread: thread.copyWith(unreadCount: 0));
    final list = supportRequestsProvider;
    if (ref.exists(list)) ref.read(list.notifier).markReadLocally(arg);
    try {
      await _repo.markRead(arg);
    } catch (_) {
      // Best effort, as on the website.
    } finally {
      _marking = false;
    }
  }

  void clearSendError() {
    if (state.sendError != null) state = state.copyWith(sendError: null);
  }

  /// Sends a reply. Returns true when it was sent (the field can be cleared).
  Future<bool> send(String text) async {
    final thread = state.thread;
    if (thread == null || state.sending) return false;
    final body = text.trim();
    if (body.isEmpty) {
      state = state.copyWith(sendError: 'Type a message first.');
      return false;
    }
    state = state.copyWith(sending: true, sendError: null);
    try {
      final message = await _repo.send(arg, body);
      if (_disposed) return true;
      final current = state.thread ?? thread;
      state = state.copyWith(
        // Writing on a resolved request reopens it.
        thread: current.copyWith(
          status: 'open',
          messages: [
            ...current.messages.where((m) => m.id != message.id),
            message,
          ],
        ),
        sending: false,
        version: state.version + 1,
      );
      final list = supportRequestsProvider;
      if (ref.exists(list)) unawaited(ref.read(list.notifier).refresh());
      return true;
    } catch (error) {
      if (_disposed) return false;
      state = state.copyWith(
        sending: false,
        sendError: supportErrorMessage(
          error,
          field: 'body',
          fallback: 'Your message could not be sent. Please try again.',
        ),
      );
      return false;
    }
  }
}
