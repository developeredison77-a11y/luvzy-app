import 'package:flutter/material.dart';

import '../../core/errors/failure.dart';
import '../../core/text/text.dart';
import 'error_note.dart';
import 'network_unavailable_view.dart';

/// The state of a page whose first load failed: the "Network Not Available"
/// screen when there is no connection, otherwise an [ErrorNote] with [title]
/// and the failure's message. [onRetry] runs for both.
class PageFailure extends StatelessWidget {
  const PageFailure({
    required this.failure,
    required this.title,
    required this.onRetry,
    this.scrollable = false,
    super.key,
  });

  final Failure failure;
  final String title;
  final VoidCallback onRetry;

  /// Scrolls when it does not fit: for a page body that is not itself
  /// scrollable.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final body = failure.isConnectionFailure
        ? NetworkUnavailableView(onRetry: onRetry)
        : ErrorNote(
            title: title,
            message: appText.failureMessage(failure),
            onRetry: onRetry,
          );
    return scrollable ? SingleChildScrollView(child: body) : body;
  }
}
