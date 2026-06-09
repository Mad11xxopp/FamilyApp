class ShoppingItem {
  final int? id;
  final String name;
  final bool isDone;
  final String? addedBy; // family member UID
  final String? commodity;
  final String? category;
  final String? unit;
  final double? unitPrice;
  final double quantity;
  final String? market;
  final DateTime? priceDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  ShoppingItem({
    this.id,
    required this.name,
    this.isDone = false,
    this.addedBy,
    this.commodity,
    this.category,
    this.unit,
    this.unitPrice,
    this.quantity = 1,
    this.market,
    this.priceDate,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  bool get hasPrice => unitPrice != null && unitPrice! > 0;

  double get lineTotal => hasPrice ? unitPrice! * quantity : 0;

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'name': name,
    'is_done': isDone ? 1 : 0,
    'added_by': addedBy,
    'commodity': commodity,
    'category': category,
    'unit': unit,
    'unit_price': unitPrice,
    'quantity': quantity,
    'market': market,
    'price_date': priceDate?.toIso8601String(),
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  factory ShoppingItem.fromMap(Map<String, dynamic> m) => ShoppingItem(
    id: m['id'] as int?,
    name: m['name'] as String,
    isDone: (m['is_done'] as int) == 1,
    addedBy: m['added_by'] as String?,
    commodity: m['commodity'] as String?,
    category: m['category'] as String?,
    unit: m['unit'] as String?,
    unitPrice: (m['unit_price'] as num?)?.toDouble(),
    quantity: (m['quantity'] as num?)?.toDouble() ?? 1,
    market: m['market'] as String?,
    priceDate:
        m['price_date'] == null
            ? null
            : DateTime.tryParse(m['price_date'] as String),
    createdAt: DateTime.parse(m['created_at'] as String),
    updatedAt: DateTime.parse(m['updated_at'] as String),
  );

  ShoppingItem copyWith({
    int? id,
    String? name,
    bool? isDone,
    String? addedBy,
    String? commodity,
    String? category,
    String? unit,
    double? unitPrice,
    double? quantity,
    String? market,
    DateTime? priceDate,
    DateTime? updatedAt,
  }) => ShoppingItem(
    id: id ?? this.id,
    name: name ?? this.name,
    isDone: isDone ?? this.isDone,
    addedBy: addedBy ?? this.addedBy,
    commodity: commodity ?? this.commodity,
    category: category ?? this.category,
    unit: unit ?? this.unit,
    unitPrice: unitPrice ?? this.unitPrice,
    quantity: quantity ?? this.quantity,
    market: market ?? this.market,
    priceDate: priceDate ?? this.priceDate,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}
