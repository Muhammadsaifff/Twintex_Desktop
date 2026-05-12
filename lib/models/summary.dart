class SummaryRow {
  final String date;
  final String tRoll;
  final String chNumber;
  final int recPcs;
  final int delPcs;
  final int balance;

  SummaryRow({
    required this.date,
    required this.tRoll,
    required this.chNumber,
    required this.recPcs,
    required this.delPcs,
    required this.balance,
  });

  Map<String, dynamic> toMap() {
    return {
      'date': date,
      'tRoll': tRoll,
      'chNumber': chNumber,
      'recPcs': recPcs,
      'delPcs': delPcs,
      'balance': balance,
    };
  }

  factory SummaryRow.fromMap(Map<String, dynamic> map) {
    return SummaryRow(
      date: map['date'] ?? '',
      tRoll: map['tRoll'] ?? '',
      chNumber: map['chNumber'] ?? '',
      recPcs: map['recPcs'] ?? 0,
      delPcs: map['delPcs'] ?? 0,
      balance: map['balance'] ?? 0,
    );
  }
}

class SummaryItem {
  final String id;
  final String size;
  final String color;
  final String type;
  final List<SummaryRow> rows;
  final int openingBalance;
  final int totalReceived;
  final int totalDelivered;
  final int closingBalance;

  SummaryItem({
    required this.id,
    required this.size,
    required this.color,
    required this.type,
    required this.rows,
    required this.openingBalance,
    required this.totalReceived,
    required this.totalDelivered,
    required this.closingBalance,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'size': size,
      'color': color,
      'type': type,
      'rows': rows.map((row) => row.toMap()).toList(),
      'openingBalance': openingBalance,
      'totalReceived': totalReceived,
      'totalDelivered': totalDelivered,
      'closingBalance': closingBalance,
    };
  }

  factory SummaryItem.fromMap(Map<String, dynamic> map) {
    return SummaryItem(
      id: map['id'] ?? '',
      size: map['size'] ?? '',
      color: map['color'] ?? '',
      type: map['type'] ?? '',
      rows: List<SummaryRow>.from(
        map['rows']?.map((x) => SummaryRow.fromMap(x)) ?? [],
      ),
      openingBalance: map['openingBalance'] ?? 0,
      totalReceived: map['totalReceived'] ?? 0,
      totalDelivered: map['totalDelivered'] ?? 0,
      closingBalance: map['closingBalance'] ?? 0,
    );
  }
}

class Summary {
  final String id;
  final String clientId;
  final String month;
  final List<SummaryItem> items;
  final DateTime createdAt;

  Summary({
    required this.id,
    required this.clientId,
    required this.month,
    required this.items,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'clientId': clientId,
      'month': month,
      'items': items.map((item) => item.toMap()).toList(),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Summary.fromMap(Map<String, dynamic> map) {
    return Summary(
      id: map['id'] ?? '',
      clientId: map['clientId'] ?? '',
      month: map['month'] ?? '',
      items: List<SummaryItem>.from(
        map['items']?.map((x) => SummaryItem.fromMap(x)) ?? [],
      ),
      createdAt: DateTime.parse(map['createdAt']),
    );
  }
}

Future<Summary> enrichSummaryWithOpeningBalances(
  Summary summary,
  Future<int> Function({
    required String clientId,
    required String currentMonth,
    required String size,
    required String color,
    required String type,
    required DateTime currentSummaryDate,
  })
  getPreviousMonthClosingBalance,
) async {
  print(
    '🔍 enrichSummaryWithOpeningBalances called for summary: ${summary.id}',
  );
  final enrichedItems = await Future.wait(
    summary.items.map((item) async {
      print(
        '🔍 Getting opening balance for item: ${item.size}-${item.color}-${item.type}',
      );
      final openingBalance = await getPreviousMonthClosingBalance(
        clientId: summary.clientId,
        currentMonth: summary.month,
        size: item.size,
        color: item.color,
        type: item.type,
        currentSummaryDate: summary.createdAt,
      );
      print(
        '🔍 Got opening balance: $openingBalance for item: ${item.size}-${item.color}-${item.type}',
      );

      return SummaryItem(
        id: item.id,
        size: item.size,
        color: item.color,
        type: item.type,
        rows: item.rows,
        openingBalance: openingBalance,
        totalReceived: item.totalReceived,
        totalDelivered: item.totalDelivered,
        closingBalance:
            openingBalance + item.totalReceived - item.totalDelivered,
      );
    }),
  );

  final enrichedSummary = Summary(
    id: summary.id,
    clientId: summary.clientId,
    month: summary.month,
    items: enrichedItems,
    createdAt: summary.createdAt,
  );

  print(
    '🔍 Enrichment completed. Summary has ${enrichedSummary.items.length} items',
  );
  for (final item in enrichedSummary.items) {
    print(
      '🔍 Final item ${item.size}-${item.color}-${item.type}: opening=${item.openingBalance}, closing=${item.closingBalance}',
    );
  }

  return enrichedSummary;
}
