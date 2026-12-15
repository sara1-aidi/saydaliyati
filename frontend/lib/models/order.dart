class OrderItem {
  final int? productId;
  final String productName;
  final int unitPrice;
  final int quantity;
  final int subtotal;

  const OrderItem({
    this.productId,
    required this.productName,
    required this.unitPrice,
    required this.quantity,
    required this.subtotal,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    final price = (json['unit_price'] as num?)?.toInt() ?? 0;
    final qty = (json['quantity'] as num?)?.toInt() ?? 0;

    return OrderItem(
      productId: (json['product_id'] as num?)?.toInt(),
      productName: (json['product_name'] ?? 'Unknown medicine').toString(),
      unitPrice: price,
      quantity: qty,
      subtotal: (json['subtotal'] as num?)?.toInt() ?? price * qty,
    );
  }
}

class CustomerOrder {
  final int id;
  final int total;
  final String status;
  final DateTime? createdAt;
  final List<OrderItem> items;

  const CustomerOrder({
    required this.id,
    required this.total,
    required this.status,
    required this.createdAt,
    required this.items,
  });

  factory CustomerOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? [];

    return CustomerOrder(
      id: (json['id'] as num?)?.toInt() ?? 0,
      total: (json['total'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? 'pending').toString(),
      createdAt: DateTime.tryParse(
        (json['created_at'] ?? '').toString(),
      ),
      items: rawItems.map((item) {
        return OrderItem.fromJson(
          Map<String, dynamic>.from(item as Map),
        );
      }).toList(),
    );
  }
}