class WalletModel {
  final String userId;
  final double balance;

  WalletModel({
    required this.userId,
    required this.balance,
  });

  factory WalletModel.fromJson(Map<String, dynamic> json) {
    return WalletModel(
      userId: (json['userId'] ?? json['user_id'])?.toString() ?? '',
      balance: double.tryParse((json['balance'] ?? json['wallet_balance'] ?? 0).toString()) ?? 0.0,
    );
  }
}
