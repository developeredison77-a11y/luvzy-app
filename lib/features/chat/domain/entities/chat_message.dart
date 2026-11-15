class ChatMessage {
  const ChatMessage({
    required this.text,
    required this.sentAt,
    required this.isMine,
  });

  final String text;
  final DateTime sentAt;
  final bool isMine;

  Map<String, Object?> toJson() => {
    'text': text,
    'sentAt': sentAt.toIso8601String(),
    'isMine': isMine,
  };

  factory ChatMessage.fromJson(Map<String, Object?> json) => ChatMessage(
    text: json['text'] as String? ?? '',
    sentAt:
        DateTime.tryParse(json['sentAt'] as String? ?? '') ?? DateTime.now(),
    isMine: json['isMine'] as bool? ?? false,
  );
}
