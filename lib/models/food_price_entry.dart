class FoodPriceEntry {
  final String category;
  final String commodity;
  final String unit;
  final String market;
  final String currency;
  final double price;
  final DateTime date;

  const FoodPriceEntry({
    required this.category,
    required this.commodity,
    required this.unit,
    required this.market,
    required this.currency,
    required this.price,
    required this.date,
  });

  String get priceLabel => '${price.toStringAsFixed(0)} $currency / $unit';
}
