class IncomeStatementHead {
  final String name;
  final double amount;

  IncomeStatementHead({required this.name, required this.amount});

  Map<String, dynamic> toMap() {
    return {'name': name, 'amount': amount};
  }

  factory IncomeStatementHead.fromMap(Map<String, dynamic> map) {
    return IncomeStatementHead(
      name: map['name'] ?? '',
      amount: map['amount']?.toDouble() ?? 0.0,
    );
  }
}

class IncomeStatement {
  final String id;
  final String month;
  final double totalRevenue;
  final Map<String, double> revenueBreakdown;
  final Map<String, double> expenseBreakdown;
  final double totalExpenses;
  final double netIncome;
  final List<IncomeStatementHead> heads;
  final DateTime createdAt;

  IncomeStatement({
    required this.id,
    required this.month,
    required this.totalRevenue,
    required this.revenueBreakdown,
    required this.expenseBreakdown,
    required this.totalExpenses,
    required this.netIncome,
    required this.heads,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'month': month,
      'totalRevenue': totalRevenue,
      'revenueBreakdown': revenueBreakdown,
      'expenseBreakdown': expenseBreakdown,
      'totalExpenses': totalExpenses,
      'netIncome': netIncome,
      'heads': heads.map((head) => head.toMap()).toList(),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory IncomeStatement.fromMap(Map<String, dynamic> map) {
    return IncomeStatement(
      id: map['id'] ?? '',
      month: map['month'] ?? '',
      totalRevenue: map['totalRevenue']?.toDouble() ?? 0.0,
      revenueBreakdown: Map<String, double>.from(map['revenueBreakdown'] ?? {}),
      expenseBreakdown: Map<String, double>.from(map['expenseBreakdown'] ?? {}),
      totalExpenses: map['totalExpenses']?.toDouble() ?? 0.0,
      netIncome: map['netIncome']?.toDouble() ?? 0.0,
      heads: List<IncomeStatementHead>.from(
        map['heads']?.map((x) => IncomeStatementHead.fromMap(x)) ?? [],
      ),
      createdAt: DateTime.parse(map['createdAt']),
    );
  }
}
