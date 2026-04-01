class InventoryItem {
  final String id;
  final String compositeId;
  final int quantity;
  final String? lotNumber;
  final DateTime? expirationDate;
  final String? barcode;
  final String? supplierId;
  final double? unitCost;
  final String? currency;
  final DateTime addedAt;
  final String? notes;

  InventoryItem({
    required this.id,
    required this.compositeId,
    this.quantity = 1,
    this.lotNumber,
    this.expirationDate,
    this.barcode,
    this.supplierId,
    this.unitCost,
    this.currency,
    required this.addedAt,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'compositeId': compositeId,
      'quantity': quantity,
      'lotNumber': lotNumber,
      'expirationDate': expirationDate?.toIso8601String(),
      'barcode': barcode,
      'supplierId': supplierId,
      'unitCost': unitCost,
      'currency': currency,
      'addedAt': addedAt.toIso8601String(),
      'notes': notes,
    };
  }

  factory InventoryItem.fromMap(Map<String, dynamic> map) {
    return InventoryItem(
      id: map['id'],
      compositeId: map['compositeId'],
      quantity: map['quantity'] ?? 1,
      lotNumber: map['lotNumber'],
      expirationDate: map['expirationDate'] != null
          ? DateTime.parse(map['expirationDate'])
          : null,
      barcode: map['barcode'],
      supplierId: map['supplierId'],
      unitCost: map['unitCost']?.toDouble(),
      currency: map['currency'] ?? 'TRY',
      addedAt: DateTime.parse(map['addedAt']),
      notes: map['notes'],
    );
  }

  InventoryItem copyWith({
    String? id,
    String? compositeId,
    int? quantity,
    String? lotNumber,
    DateTime? expirationDate,
    String? barcode,
    String? supplierId,
    double? unitCost,
    String? currency,
    DateTime? addedAt,
    String? notes,
  }) {
    return InventoryItem(
      id: id ?? this.id,
      compositeId: compositeId ?? this.compositeId,
      quantity: quantity ?? this.quantity,
      lotNumber: lotNumber ?? this.lotNumber,
      expirationDate: expirationDate ?? this.expirationDate,
      barcode: barcode ?? this.barcode,
      supplierId: supplierId ?? this.supplierId,
      unitCost: unitCost ?? this.unitCost,
      currency: currency ?? this.currency,
      addedAt: addedAt ?? this.addedAt,
      notes: notes ?? this.notes,
    );
  }

  double get totalCost => (unitCost ?? 0) * quantity;

  bool get isExpiringSoon {
    if (expirationDate == null) return false;
    final daysUntilExpiry = expirationDate!.difference(DateTime.now()).inDays;
    return daysUntilExpiry <= 30 && daysUntilExpiry >= 0;
  }

  bool get isExpired {
    if (expirationDate == null) return false;
    return expirationDate!.isBefore(DateTime.now());
  }
}
