import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/product.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<Product> _products = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _initSampleProducts();
  }

  Future<void> _initSampleProducts() async {
    final existing = await DatabaseHelper.instance.getAllProducts();
    if (existing.isEmpty) {
      await DatabaseHelper.instance.insertProduct(Product(name: 'Ноутбук', price: 25000, stock: 10));
      await DatabaseHelper.instance.insertProduct(Product(name: 'Смартфон', price: 15000, stock: 20));
      await DatabaseHelper.instance.insertProduct(Product(name: 'Навушники', price: 1500, stock: 50));
      await DatabaseHelper.instance.insertProduct(Product(name: 'Мишка', price: 500, stock: 100));
      _loadProducts();
    }
  }

  Future<void> _loadProducts() async {
    setState(() => _loading = true);
    final products = await DatabaseHelper.instance.getAllProducts();
    setState(() {
      _products = products;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _products.length,
              itemBuilder: (context, index) {
                final product = _products[index];
                return ListTile(
                  title: Text(product.name),
                  subtitle: Text('Ціна: ${product.price.toStringAsFixed(2)} грн'),
                  trailing: Text('Залишок: ${product.stock}'),
                );
              },
            ),
    );
  }
}