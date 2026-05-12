class TAccountLineItem {
  final String description;
  final String type; // 'Dr' or 'Cr'
  final double amount;

  TAccountLineItem({
    required this.description,
    required this.type,
    required this.amount,
  });

  Map<String, dynamic> toMap() {
    return {
      'description': description,
      'type': type,
      'amount': amount,
    };
  }

  factory TAccountLineItem.fromMap(Map<String, dynamic> map) {
    return TAccountLineItem(
      description: map['description'] ?? '',
      type: map['type'] ?? '',
      amount: map['amount']?.toDouble() ?? 0.0,
    );
  }
}

class TAccountHead {
  final String name;
  final String category; // 'expense' or 'revenue'
  final List<TAccountLineItem> lineItems;
  final double subtotal;

  TAccountHead({
    required this.name,
    required this.category,
    required this.lineItems,
    required this.subtotal,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'category': category,
      'lineItems': lineItems.map((item) => item.toMap()).toList(),
      'subtotal': subtotal,
    };
  }

  factory TAccountHead.fromMap(Map<String, dynamic> map) {
    return TAccountHead(
      name: map['name'] ?? '',
      category: map['category'] ?? '',
      lineItems: List<TAccountLineItem>.from(
        map['lineItems']?.map((x) => TAccountLineItem.fromMap(x)) ?? [],
      ),
      subtotal: map['subtotal']?.toDouble() ?? 0.0,
    );
  }
}

class TAccount {
  final String id;
  final String month;
  final List<TAccountHead> heads;
  final double totalExpenses;
  final double totalRevenue;
  final DateTime createdAt;

  TAccount({
    required this.id,
    required this.month,
    required this.heads,
    required this.totalExpenses,
    required this.totalRevenue,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'month': month,
      'heads': heads.map((head) => head.toMap()).toList(),
      'totalExpenses': totalExpenses,
      'totalRevenue': totalRevenue,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory TAccount.fromMap(Map<String, dynamic> map) {
    return TAccount(
      id: map['id'] ?? '',
      month: map['month'] ?? '',
      heads: List<TAccountHead>.from(
        map['heads']?.map((x) => TAccountHead.fromMap(x)) ?? [],
      ),
      totalExpenses: map['totalExpenses']?.toDouble() ?? 0.0,
      totalRevenue: map['totalRevenue']?.toDouble() ?? 0.0,
      createdAt: DateTime.parse(map['createdAt']),
    );
  }
}
