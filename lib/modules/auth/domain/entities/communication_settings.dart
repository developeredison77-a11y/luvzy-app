import 'package:equatable/equatable.dart';

/// One way a boy can reach a girl.
enum CommunicationKind { videoCall, audioCall, chat }

/// How a girl lets boys reach her: video calls, audio calls and chat. At
/// least one stays on; the server refuses all three off.
class CommunicationSettings extends Equatable {
  const CommunicationSettings({
    this.videoCall = true,
    this.audioCall = true,
    this.chat = true,
  });

  final bool videoCall;
  final bool audioCall;
  final bool chat;

  /// True when at least one way to reach her is on.
  bool get anyOn => videoCall || audioCall || chat;

  /// How many of the three are on.
  int get onCount => [videoCall, audioCall, chat].where((on) => on).length;

  bool isOn(CommunicationKind kind) => switch (kind) {
    CommunicationKind.videoCall => videoCall,
    CommunicationKind.audioCall => audioCall,
    CommunicationKind.chat => chat,
  };

  @override
  List<Object?> get props => [videoCall, audioCall, chat];
}
