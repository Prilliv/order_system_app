import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/product.dart';
import '../models/order.dart';
import '../models/order_item.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('orders.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        stock INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        total_amount REAL NOT NULL,
        status TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        quantity INTEGER NOT NULL,
        price REAL NOT NULL,
        FOREIGN KEY (order_id) REFERENCES orders (id) ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE
      )
    ''');

    // Індекси для продуктивності
    await db.execute('CREATE INDEX idx_orders_user_id ON orders(user_id)');
    await db.execute('CREATE INDEX idx_orders_status ON orders(status)');
    await db.execute('CREATE INDEX idx_order_items_order_id ON order_items(order_id)');
    await db.execute('CREATE INDEX idx_order_items_product_id ON order_items(product_id)');
    await db.execute('CREATE INDEX idx_products_name ON products(name)');
  }

  // === PRODUCTS ===
  Future<int> insertProduct(Product product) async {
    final db = await instance.database;
    return await db.insert('products', product.toMap());
  }

  Future<List<Product>> getAllProducts() async {
    final db = await instance.database;
    final result = await db.query('products');
    return result.map((map) => Product.fromMap(map)).toList();
  }

  Future<Product?> getProduct(int id) async {
    final db = await instance.database;
    final result = await db.query('products', where: 'id = ?', whereArgs: [id]);
    if (result.isNotEmpty) return Product.fromMap(result.first);
    return null;
  }

  Future<int> updateProduct(Product product) async {
    final db = await instance.database;
    return await db.update('products', product.toMap(), where: 'id = ?', whereArgs: [product.id]);
  }

  // === ORDERS with TRANSACTION ===
  /// Створити замовлення з items атомарно.
  /// Оновлює stock, підраховує total, rollback при недостатньому stock.
  Future<int?> createOrderWithItems({
    required int userId,
    required List<Map<String, dynamic>> items, // [{productId, quantity}]
    String status = 'pending',
  }) async {
    final db = await instance.database;
    return await db.transaction((txn) async {
      double totalAmount = 0.0;
      final List<Map<String, dynamic>> itemMaps = [];

      for (var item in items) {
        final productId = item['productId'] as int;
        final quantity = item['quantity'] as int;

        // Отримати продукт і перевірити stock
        final productMaps = await txn.query(
          'products',
          where: 'id = ?',
          whereArgs: [productId],
        );
        if (productMaps.isEmpty) {
          throw Exception('Продукт з ID $productId не знайдено');
        }
        final product = Product.fromMap(productMaps.first);

        if (product.stock < quantity) {
          throw Exception('Недостатньо товару "${product.name}". Доступно: ${product.stock}, потрібно: $quantity');
        }

        // Оновити stock
        await txn.update(
          'products',
          {'stock': product.stock - quantity},
          where: 'id = ?',
          whereArgs: [productId],
        );

        final itemPrice = product.price * quantity;
        totalAmount += itemPrice;

        itemMaps.add({
          'product_id': productId,
          'quantity': quantity,
          'price': product.price, // ціна на момент замовлення
        });
      }

      // Створити order
      final orderId = await txn.insert('orders', {
        'user_id': userId,
        'total_amount': totalAmount,
        'status': status,
        'created_at': DateTime.now().toIso8601String(),
      });

      // Додати items
      for (var itemMap in itemMaps) {
        await txn.insert('order_items', {
          ...itemMap,
          'order_id': orderId,
        });
      }

      return orderId;
    }).catchError((e) {
      // Rollback відбувається автоматично при exception
      print('Транзакція відкочена: $e');
      return null;
    });
  }

  // === BATCH OPERATIONS ===
  Future<void> insertMultipleItems(List<OrderItem> items) async {
    final db = await instance.database;
    final batch = db.batch();
    for (var item in items) {
      batch.insert('order_items', item.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<void> updateMultipleOrdersStatus(List<int> orderIds, String newStatus) async {
    final db = await instance.database;
    final batch = db.batch();
    for (var id in orderIds) {
      batch.update(
        'orders',
        {'status': newStatus},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<int> deleteOldOrders(DateTime before) async {
    final db = await instance.database;
    return await db.delete(
      'orders',
      where: 'created_at < ? AND status = ?',
      whereArgs: [before.toIso8601String(), 'cancelled'],
    );
  }

  // === QUERIES ===
  Future<List<Order>> getAllOrders() async {
    final db = await instance.database;
    final result = await db.query('orders', orderBy: 'created_at DESC');
    return result.map((map) => Order.fromMap(map)).toList();
  }

  Future<List<OrderItem>> getOrderItems(int orderId) async {
    final db = await instance.database;
    final result = await db.query(
      'order_items',
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
    return result.map((map) => OrderItem.fromMap(map)).toList();
  }

  Future<Map<String, dynamic>> getSalesStatistics() async {
    final db = await instance.database;
    final totalSales = await db.rawQuery('''
      SELECT SUM(total_amount) as total, COUNT(*) as count
      FROM orders WHERE status = 'completed'
    ''');
    return totalSales.first;
  }

  Future<List<Map<String, dynamic>>> getMostPopularProducts({int limit = 5}) async {
    final db = await instance.database;
    return await db.rawQuery('''
      SELECT p.id, p.name, p.price, SUM(oi.quantity) as total_sold
      FROM order_items oi
      JOIN products p ON oi.product_id = p.id
      JOIN orders o ON oi.order_id = o.id
      WHERE o.status = 'completed'
      GROUP BY p.id
      ORDER BY total_sold DESC
      LIMIT ?
    ''', [limit]);
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }
}