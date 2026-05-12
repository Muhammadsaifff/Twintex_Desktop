import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/product_attributes.dart';
import '../providers/data_provider.dart';

class ManageAttributesScreen extends StatefulWidget {
  const ManageAttributesScreen({super.key});

  @override
  State<ManageAttributesScreen> createState() => _ManageAttributesScreenState();
}

class _ManageAttributesScreenState extends State<ManageAttributesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _sizeController = TextEditingController();
  final _colorController = TextEditingController();
  final _typeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DataProvider>(context, listen: false).loadProductAttributes();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _sizeController.dispose();
    _colorController.dispose();
    _typeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Product Attributes'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.grey.shade300,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(text: 'Sizes', icon: Icon(Icons.straighten)),
            Tab(text: 'Colors', icon: Icon(Icons.palette)),
            Tab(text: 'Types', icon: Icon(Icons.category)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildSizesTab(),
          _buildColorsTab(),
          _buildTypesTab(),
        ],
      ),
    );
  }

  Widget _buildSizesTab() {
    return Consumer<DataProvider>(
      builder: (context, dataProvider, child) {
        return Column(
          children: [
            _buildAddForm(
              controller: _sizeController,
              hintText: 'Enter size',
              onAdd: () => _addSize(dataProvider),
            ),
            Expanded(
              child: _buildAttributeList(
                items: dataProvider.sizes,
                onDelete: (size) => _deleteSize(dataProvider, size),
                itemBuilder: (size) => size.name,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildColorsTab() {
    return Consumer<DataProvider>(
      builder: (context, dataProvider, child) {
        return Column(
          children: [
            _buildAddForm(
              controller: _colorController,
              hintText: 'Enter color',
              onAdd: () => _addColor(dataProvider),
            ),
            Expanded(
              child: _buildAttributeList(
                items: dataProvider.colors,
                onDelete: (color) => _deleteColor(dataProvider, color),
                itemBuilder: (color) => color.name,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTypesTab() {
    return Consumer<DataProvider>(
      builder: (context, dataProvider, child) {
        return Column(
          children: [
            _buildAddForm(
              controller: _typeController,
              hintText: 'Enter type',
              onAdd: () => _addType(dataProvider),
            ),
            Expanded(
              child: _buildAttributeList(
                items: dataProvider.types,
                onDelete: (type) => _deleteType(dataProvider, type),
                itemBuilder: (type) => type.name,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAddForm({
    required TextEditingController controller,
    required String hintText,
    required VoidCallback onAdd,
  }) {
    return Card(
      margin: const EdgeInsets.all(12),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: const TextStyle(color: Colors.grey),
                  border: const OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.black),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.black, width: 2),
                  ),
                ),
                style: const TextStyle(color: Colors.black),
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Add', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttributeList<T>({
    required List<T> items,
    required Function(T) onDelete,
    required String Function(T) itemBuilder,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox, size: 48, color: Colors.grey.shade600),
            const SizedBox(height: 12),
            Text(
              'No items added yet',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          color: Colors.white,
          child: ListTile(
            title: Text(
              itemBuilder(item),
              style: const TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w500,
              ),
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete, color: Color.fromARGB(255, 250, 0, 0)),
              onPressed: () => _confirmDelete(context, () => onDelete(item)),
            ),
          ),
        );
      },
    );
  }

  void _confirmDelete(BuildContext context, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Confirm Delete',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Are you sure you want to delete this item?',
          style: TextStyle(color: Colors.black),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              onConfirm();
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.red,
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.green,
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  bool _attributeExists(List<dynamic> attributes, String name) {
    return attributes.any((attribute) => 
      attribute.name.toLowerCase() == name.toLowerCase());
  }

  void _addSize(DataProvider dataProvider) {
    final sizeName = _sizeController.text.trim();
    if (sizeName.isNotEmpty) {
      if (_attributeExists(dataProvider.sizes, sizeName)) {
        _showErrorSnackBar('Size "$sizeName" already exists!');
        return;
      }

      final size = ProductSize(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: sizeName,
        createdAt: DateTime.now(),
      );
      dataProvider.addSize(size);
      _sizeController.clear();
      _showSuccessSnackBar('Size "$sizeName" added successfully!');
    }
  }

  void _addColor(DataProvider dataProvider) {
    final colorName = _colorController.text.trim();
    if (colorName.isNotEmpty) {
      if (_attributeExists(dataProvider.colors, colorName)) {
        _showErrorSnackBar('Color "$colorName" already exists!');
        return;
      }

      final color = ProductColor(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: colorName,
        createdAt: DateTime.now(),
      );
      dataProvider.addColor(color);
      _colorController.clear();
      _showSuccessSnackBar('Color "$colorName" added successfully!');
    }
  }

  void _addType(DataProvider dataProvider) {
    final typeName = _typeController.text.trim();
    if (typeName.isNotEmpty) {
      if (_attributeExists(dataProvider.types, typeName)) {
        _showErrorSnackBar('Type "$typeName" already exists!');
        return;
      }

      final type = ProductType(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: typeName,
        createdAt: DateTime.now(),
      );
      dataProvider.addType(type);
      _typeController.clear();
      _showSuccessSnackBar('Type "$typeName" added successfully!');
    }
  }

  void _deleteSize(DataProvider dataProvider, ProductSize size) {
    dataProvider.deleteSize(size.id);
    _showSuccessSnackBar('Size "${size.name}" deleted successfully!');
  }

  void _deleteColor(DataProvider dataProvider, ProductColor color) {
    dataProvider.deleteColor(color.id);
    _showSuccessSnackBar('Color "${color.name}" deleted successfully!');
  }

  void _deleteType(DataProvider dataProvider, ProductType type) {
    dataProvider.deleteType(type.id);
    _showSuccessSnackBar('Type "${type.name}" deleted successfully!');
  }
}