class BillRow {
  final String size;
  final String? color;
  final String? type;
  final int pcs;
  final double lbs;
  final double rate;
  final double amount;

  BillRow({
    required this.size,
    this.color,
    this.type,
    required this.pcs,
    required this.lbs,
    required this.rate,
    required this.amount,
  });

  Map<String, dynamic> toMap() {
    return {
      'size': size,
      'color': color,
      'type': type,
      'pcs': pcs,
      'lbs': lbs,
      'rate': rate,
      'amount': amount,
    };
  }

  factory BillRow.fromMap(Map<String, dynamic> map) {
    return BillRow(
      size: map['size'] ?? '',
      color: map['color'] ?? '',
      type: map['type'] ?? '',
      pcs: map['pcs'] ?? 0,
      lbs: map['lbs']?.toDouble() ?? 0.0,
      rate: map['rate']?.toDouble() ?? 0.0,
      amount: map['amount']?.toDouble() ?? 0.0,
    );
  }
}

class Bill {
  final String id;
  final String clientId;
  final String month;
  final String billNumber; // ← Make this required
  final List<BillRow> rows;
  final double subtotal;
  final double gst;
  final double total;
  final DateTime createdAt;

  Bill({
    required this.id,
    required this.clientId,
    required this.month,
    required this.billNumber, // ← Now required
    required this.rows,
    required this.subtotal,
    required this.gst,
    required this.total,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'clientId': clientId,
      'month': month,
      'billNumber': billNumber, // ← Include in serialization
      'rows': rows.map((row) => row.toMap()).toList(),
      'subtotal': subtotal,
      'gst': gst,
      'total': total,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Bill.fromMap(Map<String, dynamic> map) {
    return Bill(
      id: map['id'] ?? '',
      clientId: map['clientId'] ?? '',
      month: map['month'] ?? '',
      billNumber: map['billNumber'] ?? '', // ← Include in deserialization
      rows: List<BillRow>.from(
        map['rows']?.map((x) => BillRow.fromMap(x)) ?? [],
      ),
      subtotal: map['subtotal']?.toDouble() ?? 0.0,
      gst: map['gst']?.toDouble() ?? 0.0,
      total: map['total']?.toDouble() ?? 0.0,
      createdAt: DateTime.parse(map['createdAt']),
    );
  }
}
