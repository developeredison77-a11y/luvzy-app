import 'package:equatable/equatable.dart';

sealed class HostTermsEvent extends Equatable {
  const HostTermsEvent();

  @override
  List<Object?> get props => [];
}

/// Load the Host Terms text (also Retry).
final class HostTermsStarted extends HostTermsEvent {
  const HostTermsStarted();
}

/// She ticked the box and pressed Accept. [version] is the one the auth
/// gate holds (empty when unknown: the document's version is used).
final class HostTermsAcceptRequested extends HostTermsEvent {
  const HostTermsAcceptRequested(this.version);

  final String version;

  @override
  List<Object?> get props => [version];
}

final class HostTermsSignOutRequested extends HostTermsEvent {
  const HostTermsSignOutRequested();
}
