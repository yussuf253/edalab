class CartItem {
  final String id;
  final String name;
  final String? brand;
  final double price;
  final String? imageUrl;
  final String? description;
  final String? color;
  final String? size;
  final String? shopId;
  final String? shopName;

  /// Marketplace product page (e.g. AliExpress) the item was sourced from.
  /// Stored on the order so the shop operator can reorder it in one tap.
  final String? productUrl;
  int quantity;
  final String moduleType; // 'shopping', 'food', 'pharmacy', 'grocery'
  final List<Map<String, dynamic>>? customizations;

  CartItem({
    required this.id,
    required this.name,
    this.brand,
    required this.price,
    this.imageUrl,
    this.description,
    this.color,
    this.size,
    this.shopId,
    this.shopName,
    this.productUrl,
    this.quantity = 1,
    required this.moduleType,
    this.customizations,
  });

  double get total => price * quantity;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'brand': brand,
      'price': price,
      'imageUrl': imageUrl,
      'description': description,
      'color': color,
      'size': size,
      'shopId': shopId,
      'shopName': shopName,
      'productUrl': productUrl,
      'quantity': quantity,
      'moduleType': moduleType,
      'customizations': customizations,
    };
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      brand: json['brand']?.toString(),
      price: (json['price'] as num?)?.toDouble() ?? 0,
      imageUrl: json['imageUrl']?.toString(),
      description: json['description']?.toString(),
      color: json['color']?.toString(),
      size: json['size']?.toString(),
      shopId: json['shopId']?.toString(),
      shopName: json['shopName']?.toString(),
      productUrl: json['productUrl']?.toString(),
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      moduleType: json['moduleType']?.toString() ?? '',
      customizations: (json['customizations'] as List?)
          ?.map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
    );
  }
}

class OrderModel {
  final String id;
  final String moduleType;
  final String moduleName;
  final String status; // 'active', 'completed', 'cancelled'
  final double total;
  final DateTime createdAt;
  final DateTime? deliveredAt;
  final List<CartItem> items;
  final String? trackingInfo;

  OrderModel({
    required this.id,
    required this.moduleType,
    required this.moduleName,
    required this.status,
    required this.total,
    required this.createdAt,
    this.deliveredAt,
    this.items = const [],
    this.trackingInfo,
  });

}
