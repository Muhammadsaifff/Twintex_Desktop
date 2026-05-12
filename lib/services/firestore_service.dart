import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/client.dart';
import '../models/summary.dart';
import '../models/bill.dart';
import '../models/invoice.dart';
import '../models/t_account.dart';
import '../models/income_statement.dart';
import '../models/product_attributes.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Client operations
  Future<void> addClient(Client client) async {
    await _db.collection('clients').doc(client.id).set({
      'profile': client.toMap(),
    });
  }

  Future<List<Client>> getClients() async {
    QuerySnapshot snapshot = await _db.collection('clients').get();
    return snapshot.docs.map((doc) {
      Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
      return Client.fromMap(data['profile']);
    }).toList();
  }

  Future<Client?> getClient(String clientId) async {
    DocumentSnapshot doc = await _db.collection('clients').doc(clientId).get();
    if (doc.exists) {
      Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
      return Client.fromMap(data['profile']);
    }
    return null;
  }

Future<void> updateClient(Client client) async {
  try {
    await _db
        .collection('clients')
        .doc(client.id)
        .update({
          'profile': client.toMap()  // ← Wrap in 'profile' field to match your structure
        });
  } catch (e) {
    throw Exception('Failed to update client: $e');
  }
}

  // Add this method for deleting clients
  Future<void> deleteClient(String clientId) async {
    await _db.collection('clients').doc(clientId).delete();
  }

  // Summary operations
  Future<void> addSummary(Summary summary) async {
    await _db
        .collection('clients')
        .doc(summary.clientId)
        .collection('summaries')
        .doc(summary.id) // Use unique ID instead of month
        .set(summary.toMap());
  }

Future<List<Summary>> getSummaries(String clientId, {String? month}) async {
  QuerySnapshot snapshot = await _db
      .collection('clients')
      .doc(clientId)
      .collection('summaries')
      .get();

  List<Summary> summaries = snapshot.docs.map((doc) {
    return Summary.fromMap(doc.data() as Map<String, dynamic>);
  }).toList();

  // Optional filter by month if provided
  if (month != null) {
    summaries = summaries.where((summary) => summary.month == month).toList();
  }

  // Sort summaries by creation date (newest first)
  summaries.sort((a, b) => b.createdAt.compareTo(a.createdAt));

  return summaries;
}


  Future<List<Summary>> getSummariesByMonth(
  String clientId,
  String month,
) async {
  QuerySnapshot snapshot = await _db
      .collection('clients')
      .doc(clientId)
      .collection('summaries')
      .where('month', isEqualTo: month)
      .get();

  List<Summary> summaries = snapshot.docs.map((doc) {
    return Summary.fromMap(doc.data() as Map<String, dynamic>);
  }).toList();

  summaries.sort((a, b) => b.createdAt.compareTo(a.createdAt));

  return summaries;
}


  Future<Summary?> getSummary(String clientId, String month) async {
    // Get the most recent summary for the month
    final summaries = await getSummariesByMonth(clientId, month);
    return summaries.isNotEmpty ? summaries.first : null;
  }

  // Get opening balance for a specific item (from same month or previous month)
Future<int> getPreviousMonthClosingBalance({
  required String clientId,
  required String currentMonth,
  required String size,
  required String color,
  required String type,
  required DateTime currentSummaryDate,
}) async {
  try {
    final currentDate = DateFormat('MMMM yyyy').parse(currentMonth);
    final previousDate = DateTime(currentDate.year, currentDate.month - 1, 1);
    final previousMonth = DateFormat('MMMM yyyy').format(previousDate);

    final previousSummaries = await getSummariesByMonth(clientId, previousMonth);
    if (previousSummaries.isEmpty) return 0;

    int previousOpening = 0;
    int previousReceived = 0;
    int previousDelivered = 0;

    for (final summary in previousSummaries) {
      for (final item in summary.items) {
        if (item.size == size && item.color == color && item.type == type) {
          previousOpening = item.openingBalance; // Just take the opening balance (should be last month's closing)
          previousReceived += item.totalReceived;
          previousDelivered += item.totalDelivered;
        }
      }
    }
    
    // Calculate previous month's closing balance which becomes this month's opening
    return previousOpening + previousReceived - previousDelivered;
    
  } catch (e) {
    print('Error in getPreviousMonthClosingBalance: $e');
    return 0;
  }
}
  // Bill operations
Future<void> addBill(Bill bill) async {
  await _db
      .collection('clients')
      .doc(bill.clientId)
      .collection('bills')
      .doc(bill.id) 
      .set(bill.toMap());
}

  Future<List<Bill>> getBills(String clientId) async {
  QuerySnapshot snapshot = await _db
      .collection('clients')
      .doc(clientId)
      .collection('bills')
      .orderBy('createdAt', descending: true)  // ← Add ordering
      .get();
  return snapshot.docs.map((doc) {
    return Bill.fromMap(doc.data() as Map<String, dynamic>);
  }).toList();
}

// Temporary simplified version
Future<List<Bill>> getBillsByMonth(String clientId, String month) async {
  QuerySnapshot snapshot = await _db
      .collection('clients')
      .doc(clientId)
      .collection('bills')
      .where('month', isEqualTo: month)
      .get();
  
  // Sort manually in code
  List<Bill> bills = snapshot.docs.map((doc) {
    return Bill.fromMap(doc.data() as Map<String, dynamic>);
  }).toList();
  
  bills.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return bills;
}

  // Invoice operations
  Future<void> addInvoice(Invoice invoice) async {
    await _db
        .collection('clients')
        .doc(invoice.clientId)
        .collection('invoices')
        .doc(invoice.id)
        .set(invoice.toMap());
  }

  // Get next global invoice number (same sequence for all clients)
  Future<int> getNextInvoiceNumber(String clientId) async {
    const int startingNumber = 276; //twintex starting

    // Get count of all invoices across all clients
    QuerySnapshot snapshot = await _db.collectionGroup('invoices').get();

    // Next invoice number is simply total count + 1
    //return snapshot.docs.length + 1;

      // Add startingNumber as offset
      return startingNumber + snapshot.docs.length;
  }
  Future<List<Invoice>> getInvoices(String clientId, String month) async {
    QuerySnapshot snapshot = await _db
        .collection('clients')
        .doc(clientId)
        .collection('invoices')
        .where('month', isEqualTo: month)
        .orderBy('createdAt', descending: true)
        .get();
    return snapshot.docs.map((doc) {
      return Invoice.fromMap(doc.data() as Map<String, dynamic>);
    }).toList();
  }

  Future<List<Invoice>> getAllInvoices(String clientId) async {
    QuerySnapshot snapshot = await _db
        .collection('clients')
        .doc(clientId)
        .collection('invoices')
        .orderBy('createdAt', descending: true)
        .get();
    return snapshot.docs.map((doc) {
      return Invoice.fromMap(doc.data() as Map<String, dynamic>);
    }).toList();
  }

  // T-Account operations
  Future<void> addTAccount(TAccount tAccount) async {
    await _db
        .collection('company')
        .doc('t_accounts')
        .collection('months')
        .doc(tAccount.month)
        .set(tAccount.toMap());
  }

  Future<TAccount?> getTAccount(String month) async {
    DocumentSnapshot doc = await _db
        .collection('company')
        .doc('t_accounts')
        .collection('months')
        .doc(month)
        .get();
    if (doc.exists) {
      return TAccount.fromMap(doc.data() as Map<String, dynamic>);
    }
    return null;
  }

  // Income Statement operations
  Future<void> addIncomeStatement(IncomeStatement incomeStatement) async {
    await _db
        .collection('company')
        .doc('income_statement')
        .collection('months')
        .doc(incomeStatement.month)
        .set(incomeStatement.toMap());
  }

  Future<IncomeStatement?> getIncomeStatement(String month) async {
    DocumentSnapshot doc = await _db
        .collection('company')
        .doc('income_statement')
        .collection('months')
        .doc(month)
        .get();
    if (doc.exists) {
      return IncomeStatement.fromMap(doc.data() as Map<String, dynamic>);
    }
    return null;
  }

  Future<List<IncomeStatement>> getAllIncomeStatements() async {
    QuerySnapshot snapshot = await _db
        .collection('company')
        .doc('income_statement')
        .collection('months')
        .get();
    return snapshot.docs.map((doc) {
      return IncomeStatement.fromMap(doc.data() as Map<String, dynamic>);
    }).toList();
  }

  // Product Attributes operations
  Future<List<ProductSize>> getSizes() async {
    QuerySnapshot snapshot = await _db
        .collection('product_attributes')
        .doc('sizes')
        .collection('items')
        .orderBy('name')
        .get();
    return snapshot.docs.map((doc) {
      return ProductSize.fromMap(doc.data() as Map<String, dynamic>);
    }).toList();
  }

  Future<List<ProductColor>> getColors() async {
    QuerySnapshot snapshot = await _db
        .collection('product_attributes')
        .doc('colors')
        .collection('items')
        .orderBy('name')
        .get();
    return snapshot.docs.map((doc) {
      return ProductColor.fromMap(doc.data() as Map<String, dynamic>);
    }).toList();
  }

  Future<List<ProductType>> getTypes() async {
    QuerySnapshot snapshot = await _db
        .collection('product_attributes')
        .doc('types')
        .collection('items')
        .orderBy('name')
        .get();
    return snapshot.docs.map((doc) {
      return ProductType.fromMap(doc.data() as Map<String, dynamic>);
    }).toList();
  }

  Future<void> addSize(ProductSize size) async {
    await _db
        .collection('product_attributes')
        .doc('sizes')
        .collection('items')
        .doc(size.id)
        .set(size.toMap());
  }

  Future<void> addColor(ProductColor color) async {
    await _db
        .collection('product_attributes')
        .doc('colors')
        .collection('items')
        .doc(color.id)
        .set(color.toMap());
  }

  Future<void> addType(ProductType type) async {
    await _db
        .collection('product_attributes')
        .doc('types')
        .collection('items')
        .doc(type.id)
        .set(type.toMap());
  }

  Future<void> deleteSize(String sizeId) async {
    await _db
        .collection('product_attributes')
        .doc('sizes')
        .collection('items')
        .doc(sizeId)
        .delete();
  }

  Future<void> deleteColor(String colorId) async {
    await _db
        .collection('product_attributes')
        .doc('colors')
        .collection('items')
        .doc(colorId)
        .delete();
  }

  Future<void> deleteType(String typeId) async {
    await _db
        .collection('product_attributes')
        .doc('types')
        .collection('items')
        .doc(typeId)
        .delete();
  }

  // Additional methods for ledger screens
  Future<List<Invoice>> getInvoicesForClient(
    String clientId,
    String month,
  ) async {
    QuerySnapshot snapshot = await _db
        .collection('clients')
        .doc(clientId)
        .collection('invoices')
        .where('month', isEqualTo: month)
        .get();

    return snapshot.docs.map((doc) {
      Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
      return Invoice.fromMap(data);
    }).toList();
  }

Future<List<Bill>> getBillsForClient(String clientId, String month) async {
  return await getBillsByMonth(clientId, month);
}


  Future<Summary?> getSummaryForClient(String clientId, String month) async {
    DocumentSnapshot doc = await _db
        .collection('clients')
        .doc(clientId)
        .collection('summaries')
        .doc(month)
        .get();

    if (doc.exists) {
      Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
      return Summary.fromMap(data);
    }
    return null;
  }

  Future<IncomeStatement?> getIncomeStatementForMonth(String month) async {

    // If not found, generate it from transaction data
    return await generateIncomeStatementForMonth(month);
  }

  Future<IncomeStatement?> getIncomeStatementForYear(int year) async {
    // Generate yearly income statement by aggregating monthly data
    return await generateIncomeStatementForYear(year);
  }

  Future<IncomeStatement> generateIncomeStatementForMonth(String month) async {
    try {
      // Get T-account data for the month
      final tAccount = await getTAccount(month);

      Map<String, double> revenueBreakdown = {};
      Map<String, double> expenseBreakdown = {};

      if (tAccount != null) {
        // Extract revenue and expense breakdowns from T-accounts
        for (final head in tAccount.heads) {
          if (head.category == 'revenue') {
            revenueBreakdown[head.name] = head.subtotal;
          } else if (head.category == 'expense') {
            expenseBreakdown[head.name] = head.subtotal;
          }
        }
      }

      // Calculate totals from T-accounts
      double totalRevenue = revenueBreakdown.values.fold(
        0.0,
        (total, amount) => total + amount,
      );
      double totalExpenses = expenseBreakdown.values.fold(
        0.0,
        (total, amount) => total + amount,
      );
      double netIncome = totalRevenue - totalExpenses;

      // Create income statement from T-account data
      IncomeStatement incomeStatement = IncomeStatement(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        month: month,
        totalRevenue: totalRevenue,
        totalExpenses: totalExpenses,
        netIncome: netIncome,
        expenseBreakdown: expenseBreakdown,
        revenueBreakdown: revenueBreakdown, // Add revenue breakdown
        heads:
            tAccount?.heads
                .map(
                  (head) => IncomeStatementHead(
                    name: head.name,
                    amount: head.subtotal,
                  ),
                )
                .toList() ??
            [], // Convert T-account heads to IncomeStatementHead
        createdAt: DateTime.now(),
      );

      // Save to Firestore for future use
      await _db
          .collection('income_statements')
          .doc(month)
          .set(incomeStatement.toMap());

      return incomeStatement;
    } catch (e) {
      // Error generating income statement
      // Return empty income statement if generation fails
      return IncomeStatement(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        month: month,
        totalRevenue: 0.0,
        revenueBreakdown: {},
        totalExpenses: 0.0,
        netIncome: 0.0,
        expenseBreakdown: {},
        heads: [],
        createdAt: DateTime.now(),
      );
    }
  }

  Future<IncomeStatement> generateIncomeStatementForYear(int year) async {
    try {
      double totalRevenue = 0.0;
      Map<String, double> revenueBreakdown = {};
      Map<String, double> expenseBreakdown = {};

      // Generate income statements for all 12 months
      for (int month = 1; month <= 12; month++) {
        String monthKey = '${_getMonthName(month)} $year';
        IncomeStatement monthlyStatement =
            await generateIncomeStatementForMonth(monthKey);

        totalRevenue += monthlyStatement.totalRevenue;

        // Aggregate revenue breakdown
        for (var entry in monthlyStatement.revenueBreakdown.entries) {
          if (revenueBreakdown.containsKey(entry.key)) {
            revenueBreakdown[entry.key] =
                revenueBreakdown[entry.key]! + entry.value;
          } else {
            revenueBreakdown[entry.key] = entry.value;
          }
        }

        // Aggregate expense breakdown
        for (var entry in monthlyStatement.expenseBreakdown.entries) {
          if (expenseBreakdown.containsKey(entry.key)) {
            expenseBreakdown[entry.key] =
                expenseBreakdown[entry.key]! + entry.value;
          } else {
            expenseBreakdown[entry.key] = entry.value;
          }
        }
      }

      double totalExpenses = expenseBreakdown.values.fold(
        0.0,
        (total, amount) => total + amount,
      );
      double netIncome = totalRevenue - totalExpenses;

      return IncomeStatement(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        month: 'Year $year',
        totalRevenue: totalRevenue,
        revenueBreakdown: revenueBreakdown,
        totalExpenses: totalExpenses,
        netIncome: netIncome,
        expenseBreakdown: expenseBreakdown,
        heads: [],
        createdAt: DateTime.now(),
      );
    } catch (e) {
      // Error generating yearly income statement
      return IncomeStatement(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        month: 'Year $year',
        totalRevenue: 0.0,
        revenueBreakdown: {},
        totalExpenses: 0.0,
        netIncome: 0.0,
        expenseBreakdown: {},
        heads: [],
        createdAt: DateTime.now(),
      );
    }
  }

  String _getMonthName(int month) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return months[month - 1];
  }

// Update the deleteBill method in FirestoreService
Future<void> deleteBill(String clientId, String billId) async {
  await _db
      .collection('clients')
      .doc(clientId)
      .collection('bills')
      .doc(billId)  // Use bill ID instead of month
      .delete();
}

Future<void> deleteInvoice(String clientId, String invoiceId) async {
  await _db.collection('clients')
      .doc(clientId)
      .collection('invoices')
      .doc(invoiceId)
      .delete();
  }

Future<void> deleteSummary(String clientId, String summaryId) async {
  await _db
      .collection('clients')
      .doc(clientId)
      .collection('summaries')
      .doc(summaryId)
      .delete();
}

}






