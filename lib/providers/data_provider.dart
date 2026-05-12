import 'package:flutter/material.dart';
import '../models/client.dart';
import '../models/summary.dart';
import '../models/bill.dart';
import '../models/invoice.dart';
import '../models/t_account.dart';
import '../models/income_statement.dart';
import '../models/product_attributes.dart';
import '../services/firestore_service.dart';

class DataProvider with ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  List<Client> _clients = [];
  List<Summary> _summaries = [];
  List<Bill> _bills = [];
  List<Invoice> _invoices = [];
  TAccount? _currentTAccount;
  IncomeStatement? _currentIncomeStatement;
  List<ProductSize> _sizes = [];
  List<ProductColor> _colors = [];
  List<ProductType> _types = [];

  bool _isLoading = false;
  String? _errorMessage;

  // Getters
  List<Client> get clients => _clients;
  List<Summary> get summaries => _summaries;
  List<Bill> get bills => _bills;
  List<Invoice> get invoices => _invoices;
  TAccount? get currentTAccount => _currentTAccount;
  IncomeStatement? get currentIncomeStatement => _currentIncomeStatement;
  List<ProductSize> get sizes => _sizes;
  List<ProductColor> get colors => _colors;
  List<ProductType> get types => _types;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // Client operations
  Future<void> loadClients() async {
    try {
      _setLoading(true);
      _clearError();
      _clients = await _firestoreService.getClients();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load clients: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> addClient(Client client) async {
    try {
      _setLoading(true);
      _clearError();
      await _firestoreService.addClient(client);
      _clients.add(client);
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to add client: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> updateClient(Client client) async {
  try {
    _setLoading(true);
    _clearError();
    
    await _firestoreService.updateClient(client);
    
    final index = _clients.indexWhere((c) => c.id == client.id);
    if (index != -1) {
      _clients[index] = client;
      notifyListeners();
      return true;
    } else {
      _setError('Client not found in local list');
      return false;
    }
  } catch (e) {
    _setError('Failed to update client: $e');
    return false;
  } finally {
    _setLoading(false);
  }
}


  // Add this method for deleting clients
  Future<bool> deleteClient(String clientId) async {
    try {
      _setLoading(true);
      _clearError();
      await _firestoreService.deleteClient(clientId);
      _clients.removeWhere((client) => client.id == clientId);
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to delete client: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Summary operations
  Future<void> loadSummaries(String clientId) async {
    try {
      _setLoading(true);
      _clearError();
      final rawSummaries = await _firestoreService.getSummaries(clientId);

      // Enrich summaries with correct opening balances
      _summaries = await Future.wait(
        rawSummaries.map(
          (summary) => enrichSummaryWithOpeningBalances(
            summary,
            _firestoreService.getPreviousMonthClosingBalance,
          ),
        ),
      );

      notifyListeners();
    } catch (e) {
      _setError('Failed to load summaries: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> addSummary(Summary summary) async {
    try {
      _setLoading(true);
      _clearError();
      await _firestoreService.addSummary(summary);
      _summaries.add(summary);
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to add summary: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Get previous month's closing balance for an item
  Future<int> getPreviousMonthClosingBalance(
    String clientId,
    String currentMonth,
    String size,
    String color,
    String type,
    DateTime currentSummaryDate,
  ) async {
    try {
      debugPrint('📦 DataProvider: Getting balance for month: "$currentMonth"');
      return await _firestoreService.getPreviousMonthClosingBalance(
        clientId: clientId,
        currentMonth: currentMonth,
        size: size,
        color: color,
        type: type,
        currentSummaryDate: currentSummaryDate,
      );
    } catch (e) {
      _setError('Failed to get previous balance: $e');
      return 0;
    }
  }

  // Bill operations
  Future<void> loadBills(String clientId) async {
    try {
      _setLoading(true);
      _clearError();
      _bills = await _firestoreService.getBills(clientId);
      notifyListeners();
    } catch (e) {
      _setError('Failed to load bills: $e');
    } finally {
      _setLoading(false);
    }
  }

  // ADD THIS METHOD - Get bills by month for bill number generation
  Future<List<Bill>> getBillsByMonth(String clientId, String month) async {
    try {
      return await _firestoreService.getBillsByMonth(clientId, month);
    } catch (e) {
      _setError('Failed to load bills by month: $e');
      return [];
    }
  }

  Future<bool> addBill(Bill bill) async {
    try {
      _setLoading(true);
      _clearError();
      await _firestoreService.addBill(bill);
      _bills.add(bill);
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to add bill: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Invoice operations
  Future<void> loadInvoices(String clientId, String month) async {
    try {
      _setLoading(true);
      _clearError();
      _invoices = await _firestoreService.getInvoices(clientId, month);
      notifyListeners();
    } catch (e) {
      _setError('Failed to load invoices: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> addInvoice(Invoice invoice) async {
    try {
      _setLoading(true);
      _clearError();
      await _firestoreService.addInvoice(invoice);
      _invoices.add(invoice);
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to add invoice: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Get next global invoice number (same sequence for all clients)
  Future<int> getNextInvoiceNumber(String clientId) async {
    try {
      return await _firestoreService.getNextInvoiceNumber(clientId);
    } catch (e) {
      _setError('Failed to get invoice number: $e');
      return 1; // Default to 1 if error
    }
  }

  // T-Account operations
  Future<void> loadTAccount(String month) async {
    try {
      _setLoading(true);
      _clearError();
      _currentTAccount = await _firestoreService.getTAccount(month);
      notifyListeners();
    } catch (e) {
      _setError('Failed to load T-Account: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> saveTAccount(TAccount tAccount) async {
    try {
      _setLoading(true);
      _clearError();
      await _firestoreService.addTAccount(tAccount);
      _currentTAccount = tAccount;
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to save T-Account: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Income Statement operations
  Future<void> loadIncomeStatement(String month) async {
    try {
      _setLoading(true);
      _clearError();
      _currentIncomeStatement = await _firestoreService.getIncomeStatement(
        month,
      );
      notifyListeners();
    } catch (e) {
      _setError('Failed to load income statement: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> generateIncomeStatement(String month) async {
    try {
      _setLoading(true);
      _clearError();

      // Load T-Account data for the month
      final tAccount = await _firestoreService.getTAccount(month);
      if (tAccount == null) {
        _setError('No T-Account data found for $month');
        return false;
      }

      // Calculate expense breakdown
      Map<String, double> expenseBreakdown = {};
      for (final head in tAccount.heads) {
        if (head.category == 'expense') {
          expenseBreakdown[head.name] = head.subtotal;
        }
      }

      // Create revenue breakdown
      Map<String, double> revenueBreakdown = {};
      for (final head in tAccount.heads) {
        if (head.category == 'revenue') {
          revenueBreakdown[head.name] = head.subtotal;
        }
      }

      // Create income statement
      final incomeStatement = IncomeStatement(
        id: 'income_$month',
        month: month,
        totalRevenue: tAccount.totalRevenue,
        revenueBreakdown: revenueBreakdown,
        expenseBreakdown: expenseBreakdown,
        totalExpenses: tAccount.totalExpenses,
        netIncome: tAccount.totalRevenue - tAccount.totalExpenses,
        heads: tAccount.heads
            .map(
              (head) =>
                  IncomeStatementHead(name: head.name, amount: head.subtotal),
            )
            .toList(),
        createdAt: DateTime.now(),
      );

      await _firestoreService.addIncomeStatement(incomeStatement);
      _currentIncomeStatement = incomeStatement;
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to generate income statement: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Utility methods
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _errorMessage = error;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }

  void clearError() {
    _clearError();
    notifyListeners();
  }

  Client? getClientById(String clientId) {
    try {
      return _clients.firstWhere((client) => client.id == clientId);
    } catch (e) {
      return null;
    }
  }

  // Get all bills for a specific client
  Future<List<Bill>> getBillsForClient(String clientId) async {
    return await _firestoreService.getBills(clientId);
  }

  // Get all summaries for a specific client
  Future<List<Summary>> getSummariesForClient(String clientId) async {
    final rawSummaries = await _firestoreService.getSummaries(clientId);

    // Enrich summaries with correct opening balances
    return await Future.wait(
      rawSummaries.map(
        (summary) => enrichSummaryWithOpeningBalances(
          summary,
          _firestoreService.getPreviousMonthClosingBalance,
        ),
      ),
    );
  }

  // Get all invoices for a specific client
  Future<List<Invoice>> getInvoicesForClient(String clientId) async {
    return await _firestoreService.getAllInvoices(clientId);
  }

  // Product Attributes Management
  Future<void> loadProductAttributes() async {
    try {
      _setLoading(true);
      _clearError();
      _sizes = await _firestoreService.getSizes();
      _colors = await _firestoreService.getColors();
      _types = await _firestoreService.getTypes();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load product attributes: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> addSize(ProductSize size) async {
    try {
      await _firestoreService.addSize(size);
      _sizes.add(size);
      notifyListeners();
    } catch (e) {
      _setError('Failed to add size: $e');
    }
  }

  Future<void> addColor(ProductColor color) async {
    try {
      await _firestoreService.addColor(color);
      _colors.add(color);
      notifyListeners();
    } catch (e) {
      _setError('Failed to add color: $e');
    }
  }

  Future<void> addType(ProductType type) async {
    try {
      await _firestoreService.addType(type);
      _types.add(type);
      notifyListeners();
    } catch (e) {
      _setError('Failed to add type: $e');
    }
  }

  Future<void> deleteSize(String sizeId) async {
    try {
      await _firestoreService.deleteSize(sizeId);
      _sizes.removeWhere((size) => size.id == sizeId);
      notifyListeners();
    } catch (e) {
      _setError('Failed to delete size: $e');
    }
  }

  Future<void> deleteColor(String colorId) async {
    try {
      await _firestoreService.deleteColor(colorId);
      _colors.removeWhere((color) => color.id == colorId);
      notifyListeners();
    } catch (e) {
      _setError('Failed to delete color: $e');
    }
  }

  Future<void> deleteType(String typeId) async {
    try {
      await _firestoreService.deleteType(typeId);
      _types.removeWhere((type) => type.id == typeId);
      notifyListeners();
    } catch (e) {
      _setError('Failed to delete type: $e');
    }
  }

  // 🔹 Delete Bill (per month)
Future<bool> deleteBill(String clientId, String billId) async {
  try {
    _setLoading(true);
    _clearError();
    await _firestoreService.deleteBill(clientId, billId);
    _bills.removeWhere((bill) => bill.id == billId);
    notifyListeners();
    return true;
  } catch (e) {
    _setError('Failed to delete bill: $e');
    return false;
  } finally {
    _setLoading(false);
  }
}

  // 🔹 Delete Invoice (per single invoiceId)
  Future<bool> deleteInvoice(String clientId, String invoiceId) async {
    try {
      _setLoading(true);
      _clearError();
      await _firestoreService.deleteInvoice(clientId, invoiceId);
      _invoices.removeWhere((invoice) => invoice.id == invoiceId);
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to delete invoice: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> deleteSummary(String clientId, String summaryId) async {
    try {
      _setLoading(true);
      _clearError();
      await _firestoreService.deleteSummary(clientId, summaryId);
      _summaries.removeWhere((summary) => summary.id == summaryId);
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Failed to delete summary: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }
}