class WithdrawalRequest {
  const WithdrawalRequest({
    required this.amount,
    required this.method,
    required this.date,
    required this.status,
  });

  final double amount;
  final String method;
  final String date;
  final String status;

  Map<String, Object?> toJson() => {
    'amount': amount,
    'method': method,
    'date': date,
    'status': status,
  };

  factory WithdrawalRequest.fromJson(Map<String, Object?> json) =>
      WithdrawalRequest(
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        method: json['method'] as String? ?? 'Demo method',
        date: json['date'] as String? ?? '',
        status: json['status'] as String? ?? 'Pending review',
      );
}
