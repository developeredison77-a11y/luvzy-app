import '../../../../core/errors/failure.dart';
import '../../../auth/domain/entities/communication_settings.dart';

/// A communication save was refused because the settings changed on the
/// server since the app loaded them (409 `stale_settings`). Nothing was
/// written; [current] is what the server holds now.
class StaleCommunicationSettings extends Failure {
  const StaleCommunicationSettings({
    required this.current,
    super.statusCode,
    super.serverMessage,
  }) : super(FailureKind.conflict, code: staleCode);

  /// The server's `code` for this refusal.
  static const staleCode = 'stale_settings';

  final CommunicationSettings current;

  @override
  List<Object?> get props => [...super.props, current];
}
