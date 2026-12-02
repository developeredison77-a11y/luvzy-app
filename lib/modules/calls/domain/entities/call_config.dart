import 'package:equatable/equatable.dart';

/// Server call settings (`GET /calls/config`).
class CallConfig extends Equatable {
  const CallConfig({
    required this.enabled,
    this.appId,
    this.ringTimeoutSeconds = 45,
    this.heartbeatIntervalSeconds = 15,
  });

  final bool enabled;
  final String? appId;
  final int ringTimeoutSeconds;

  /// How often a live call reports to the server.
  final int heartbeatIntervalSeconds;

  @override
  List<Object?> get props => [
    enabled,
    appId,
    ringTimeoutSeconds,
    heartbeatIntervalSeconds,
  ];
}
