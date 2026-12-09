import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  Map<String, dynamic>? _stats;
  List<Map<String, dynamic>> _popular = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _loading = true);
    final stats = await DatabaseHelper.instance.getSalesStatistics();
    final popular = await DatabaseHelper.instance.getMostPopularProducts();
    setState(() {
      _stats = stats;
      _popular = popular;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadStats,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text('Статистика продажів', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Загальна сума продажів: ${_stats?['total']?.toStringAsFixed(2) ?? '0'} грн'),
                          Text('Кількість завершених замовлень: ${_stats?['count'] ?? 0}'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Найпопулярніші продукти', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  ..._popular.map((p) => Card(
                        child: ListTile(
                          title: Text(p['name'] as String),
                          subtitle: Text('Продано: ${p['total_sold']} шт.'),
                          trailing: Text('${(p['price'] as double).toStringAsFixed(2)} грн'),
                        ),
                      )),
                  if (_popular.isEmpty) const Text('Немає даних про продажі'),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () async {
                      // Приклад batch: оновити статус декількох замовлень
                      await DatabaseHelper.instance.updateMultipleOrdersStatus([1, 2], 'completed');
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Статуси оновлено (batch)')),
                      );
                      _loadStats();
                    },
                    child: const Text('Batch: Позначити замовлення 1 і 2 як completed'),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      final deleted = await DatabaseHelper.instance.deleteOldOrders(
                        DateTime.now().subtract(const Duration(days: 30)),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Видалено старих cancelled замовлень: $deleted')),
                      );
                    },
                    child: const Text('Видалити старі cancelled замовлення'),
                  ),
                ],
              ),
            ),
    );
  }
}