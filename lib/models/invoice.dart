class InvoiceRow {
  final double kg;
  final double lbs;
  final String description;
  final double rate;
  final double exclTax;
  final double gst;
  final double total;

  InvoiceRow({
    required this.kg,
    required this.lbs,
    required this.description,
    required this.rate,
    required this.exclTax,
    required this.gst,
    required this.total,
  });

  Map<String, dynamic> toMap() {
    return {
      'kg': kg,
      'lbs': lbs,
      'description': description,
      'rate': rate,
      'exclTax': exclTax,
      'gst': gst,
      'total': total,
    };
  }

  factory InvoiceRow.fromMap(Map<String, dynamic> map) {
  return InvoiceRow(
    kg: map['kg']?.toDouble() ?? 0.0,
    lbs: map['lbs']?.toDouble() ?? 0.0,
    description: map['description']?.toString() ?? '',  // Handle null string
    rate: map['rate']?.toDouble() ?? 0.0,
    exclTax: map['exclTax']?.toDouble() ?? 0.0,
    gst: map['gst']?.toDouble() ?? 0.0,
    total: map['total']?.toDouble() ?? 0.0,
  );
}
}

class Invoice {
  final String id;
  final String clientId;
  final String month;
  final DateTime date; // Added date field
  final String invoiceNumber;
  final List<InvoiceRow> rows;
  final double subtotal;
  final double totalGst;
  final double grandTotal;
  final DateTime createdAt;

  Invoice({
    required this.id,
    required this.clientId,
    required this.month,
    required this.date, // Added date parameter
    required this.invoiceNumber,
    required this.rows,
    required this.subtotal,
    required this.totalGst,
    required this.grandTotal,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'clientId': clientId,
      'month': month,
      'date': date.toIso8601String(), // Added date to map
      'invoiceNumber': invoiceNumber,
      'rows': rows.map((row) => row.toMap()).toList(),
      'subtotal': subtotal,
      'totalGst': totalGst,
      'grandTotal': grandTotal,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Invoice.fromMap(Map<String, dynamic> map) {
  return Invoice(
    id: map['id']?.toString() ?? '',  // Handle null and convert to string
    clientId: map['clientId']?.toString() ?? '',
    month: map['month']?.toString() ?? '',
    date: map['date'] != null ? DateTime.parse(map['date']!.toString()) : DateTime.now(),
    invoiceNumber: map['invoiceNumber']?.toString() ?? '',
    rows: List<InvoiceRow>.from(
      (map['rows'] as List<dynamic>?)?.map((x) => InvoiceRow.fromMap(x)) ?? [],
    ),
    subtotal: map['subtotal']?.toDouble() ?? 0.0,
    totalGst: map['totalGst']?.toDouble() ?? 0.0,
    grandTotal: map['grandTotal']?.toDouble() ?? 0.0,
    createdAt: map['createdAt'] != null 
        ? DateTime.parse(map['createdAt']!.toString()) 
        : DateTime.now(),
  );
}
  }
