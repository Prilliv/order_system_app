import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/order.dart';
import 'order_details_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<Order> _orders = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() => _loading = true);
    final orders = await DatabaseHelper.instance.getAllOrders();
    setState(() {
      _orders = orders;
      _loading = false;
    });
  }

  Future<void> _createSampleOrder() async {
    // Приклад створення замовлення
    final result = await DatabaseHelper.instance.createOrderWithItems(
      userId: 1,
      items: [
        {'productId': 1, 'quantity': 2},
        {'productId': 2, 'quantity': 1},
      ],
    );
    if (result != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Замовлення #$result створено')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Помилка створення замовлення (rollback)')),
      );
    }
    _loadOrders();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _orders.isEmpty
              ? const Center(child: Text('Немає замовлень'))
              : ListView.builder(
                  itemCount: _orders.length,
                  itemBuilder: (context, index) {
                    final order = _orders[index];
                    return ListTile(
                      title: Text('Замовлення #${order.id}'),
                      subtitle: Text(
                        'Сума: ${order.totalAmount.toStringAsFixed(2)} грн | Статус: ${order.status}\n'
                        'Дата: ${order.createdAt.toLocal().toString().substring(0, 16)}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OrderDetailsScreen(order: order),
                          ),
                        ).then((_) => _loadOrders());
                      },
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _createSampleOrder,
        child: const Icon(Icons.add),
      ),
    );
  }
}