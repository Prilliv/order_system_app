import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/order.dart';
import '../models/order_item.dart';
import '../models/product.dart';

class OrderDetailsScreen extends StatefulWidget {
  final Order order;
  const OrderDetailsScreen({super.key, required this.order});

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  List<OrderItem> _items = [];
  Map<int, Product> _products = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    final items = await DatabaseHelper.instance.getOrderItems(widget.order.id!);
    final products = await DatabaseHelper.instance.getAllProducts();
    final productMap = {for (var p in products) p.id!: p};
    setState(() {
      _items = items;
      _products = productMap;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Деталі замовлення #${widget.order.id}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Користувач: ${widget.order.userId}', style: const TextStyle(fontSize: 16)),
                  Text('Сума: ${widget.order.totalAmount.toStringAsFixed(2)} грн', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Text('Статус: ${widget.order.status}'),
                  Text('Дата: ${widget.order.createdAt.toLocal()}'),
                  const SizedBox(height: 20),
                  const Text('Товари:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Expanded(
                    child: ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        final product = _products[item.productId];
                        return ListTile(
                          title: Text(product?.name ?? 'Невідомий продукт'),
                          subtitle: Text('Кількість: ${item.quantity} x ${item.price.toStringAsFixed(2)} грн'),
                          trailing: Text('${(item.quantity * item.price).toStringAsFixed(2)} грн'),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}