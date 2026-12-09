class PricingModel {
  final double basePrice;

  PricingModel({
    required this.basePrice,
  });

  factory PricingModel.fromJson(Map<String, dynamic> json) {
    return PricingModel(
      basePrice: (json['basePrice'] ?? json['base_price'] ?? 5.0).toDouble(),
    );
  }
}
