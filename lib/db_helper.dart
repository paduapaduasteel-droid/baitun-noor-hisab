import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class MosqueSettings {
  final int id;
  final String mosqueName;
  final double openingCash;
  final double openingBank;

  MosqueSettings({
    required this.id,
    required this.mosqueName,
    required this.openingCash,
    required this.openingBank,
  });

  factory MosqueSettings.fromMap(Map<String, dynamic> map) => MosqueSettings(
        id: map['id'],
        mosqueName: map['mosque_name'],
        openingCash: (map['opening_cash'] as num).toDouble(),
        openingBank: (map['opening_bank'] as num).toDouble(),
      );
}

class CategoryModel {
  final int? id;
  final String title;
  final String type; // 'income' or 'expense'

  CategoryModel({this.id, required this.title, required this.type});

  factory CategoryModel.fromMap(Map<String, dynamic> map) => CategoryModel(
        id: map['id'],
        title: map['title'],
        type: map['type'],
      );

  Map<String, dynamic> toMap() => {'id': id, 'title': title, 'type': type};
}

class DonorModel {
  final int? id;
  final String name;
  final String phone;
  final double monthlyAmount;
  final String defaultCategory;

  DonorModel({
    this.id,
    required this.name,
    required this.phone,
    required this.monthlyAmount,
    required this.defaultCategory,
  });

  factory DonorModel.fromMap(Map<String, dynamic> map) => DonorModel(
        id: map['id'],
        name: map['name'],
        phone: map['phone'] ?? '',
        monthlyAmount: (map['monthly_amount'] as num).toDouble(),
        defaultCategory: map['default_category'] ?? 'মাসিক চাঁদা',
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'monthly_amount': monthlyAmount,
        'default_category': defaultCategory,
      };
}

class ProjectModel {
  final int? id;
  final String title;
  final String status; // 'ongoing' or 'completed'
  final String createdAt;

  ProjectModel({
    this.id,
    required this.title,
    required this.status,
    required this.createdAt,
  });

  factory ProjectModel.fromMap(Map<String, dynamic> map) => ProjectModel(
        id: map['id'],
        title: map['title'],
        status: map['status'],
        createdAt: map['created_at'],
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'status': status,
        'created_at': createdAt,
      };
}

class TransactionModel {
  final int? id;
  final String date; // YYYY-MM-DD
  final String type; // 'income', 'expense', 'transfer'
  final String paymentMode; // 'cash', 'bank'
  final String? transferType; // 'bank_to_cash', 'cash_to_bank'
  final String categoryTitle;
  final double amount;
  final String note;
  final int? donorId;
  final String? billingMonth; // YYYY-MM
  final int? projectId;

  TransactionModel({
    this.id,
    required this.date,
    required this.type,
    required this.paymentMode,
    this.transferType,
    required this.categoryTitle,
    required this.amount,
    required this.note,
    this.donorId,
    this.billingMonth,
    this.projectId,
  });

  factory TransactionModel.fromMap(Map<String, dynamic> map) =>
      TransactionModel(
        id: map['id'],
        date: map['date'],
        type: map['type'],
        paymentMode: map['payment_mode'],
        transferType: map['transfer_type'],
        categoryTitle: map['category_title'],
        amount: (map['amount'] as num).toDouble(),
        note: map['note'] ?? '',
        donorId: map['donor_id'],
        billingMonth: map['billing_month'],
        projectId: map['project_id'],
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'type': type,
        'payment_mode': paymentMode,
        'transfer_type': transferType,
        'category_title': categoryTitle,
        'amount': amount,
        'note': note,
        'donor_id': donorId,
        'billing_month': billingMonth,
        'project_id': projectId,
      };
}

class BalanceSummary {
  final double cashInHand;
  final double bankBalance;
  final double totalBalance;
  final double monthIncome;
  final double monthExpense;

  BalanceSummary({
    required this.cashInHand,
    required this.bankBalance,
    required this.totalBalance,
    required this.monthIncome,
    required this.monthExpense,
  });
}

class DBHelper {
  static final DBHelper instance = DBHelper._init();
  static Database? _database;

  DBHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('mosque_hisab.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE settings (
        id INTEGER PRIMARY KEY,
        mosque_name TEXT NOT NULL,
        opening_cash REAL NOT NULL,
        opening_bank REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        type TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE donors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        monthly_amount REAL NOT NULL,
        default_category TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE projects (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        status TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        type TEXT NOT NULL,
        payment_mode TEXT NOT NULL,
        transfer_type TEXT,
        category_title TEXT NOT NULL,
        amount REAL NOT NULL,
        note TEXT,
        donor_id INTEGER,
        billing_month TEXT,
        project_id INTEGER
      )
    ''');

    // ডিফল্ট মসজিদ সেটিংস
    await db.insert('settings', {
      'id': 1,
      'mosque_name': 'বায়তুন নূর জামে মসজিদ',
      'opening_cash': 0.0,
      'opening_bank': 0.0,
    });

    // ২০২৫ সালের হিসাব অনুযায়ী ডিফল্ট খাতসমূহ
    final defaultIncomeCats = [
      'জুমার বাটি',
      'দানবাক্স',
      'মাসিক চাঁদা',
      'জমি লাগিয়ত ও ধান',
      'বিদ্যুৎ বিল অনুদান',
      'মৌসুমি কালেকশন (তারাবীহ/ইফতার/ঈদ)',
      'ব্যক্তিগত অনুদান',
      'বিবিধ আয়',
    ];
    for (final cat in defaultIncomeCats) {
      await db.insert('categories', {'title': cat, 'type': 'income'});
    }

    final defaultExpenseCats = [
      'ইমাম ও মুয়াজ্জিন বেতন',
      'খতিব সম্মানি',
      'বোনাস ও হাদিয়া',
      'বিদ্যুৎ বিল',
      'উন্নয়ন ও মেরামত',
      'মসজিদের খুচরা খরচ',
    ];
    for (final cat in defaultExpenseCats) {
      await db.insert('categories', {'title': cat, 'type': 'expense'});
    }
  }

  // --- Settings ---
  Future<MosqueSettings> getSettings() async {
    final db = await instance.database;
    final res = await db.query('settings', where: 'id = 1');
    return MosqueSettings.fromMap(res.first);
  }

  Future<void> updateSettings(
      String name, double openingCash, double openingBank) async {
    final db = await instance.database;
    await db.update(
      'settings',
      {
        'mosque_name': name,
        'opening_cash': openingCash,
        'opening_bank': openingBank,
      },
      where: 'id = 1',
    );
  }

  // --- Categories ---
  Future<List<CategoryModel>> getCategories(String type) async {
    final db = await instance.database;
    final res = await db.query('categories',
        where: 'type = ?', whereArgs: [type], orderBy: 'id ASC');
    return res.map((e) => CategoryModel.fromMap(e)).toList();
  }

  Future<void> addCategory(String title, String type) async {
    final db = await instance.database;
    await db.insert('categories', {'title': title, 'type': type});
  }

  Future<void> deleteCategory(int id) async {
    final db = await instance.database;
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  // --- Donors ---
  Future<List<DonorModel>> getDonors() async {
    final db = await instance.database;
    final res = await db.query('donors', orderBy: 'name ASC');
    return res.map((e) => DonorModel.fromMap(e)).toList();
  }

  Future<void> insertDonor(DonorModel donor) async {
    final db = await instance.database;
    await db.insert('donors', donor.toMap());
  }

  Future<void> deleteDonor(int id) async {
    final db = await instance.database;
    await db.delete('donors', where: 'id = ?', whereArgs: [id]);
  }

  Future<Set<int>> getPaidDonorIdsForMonth(String yearMonth) async {
    final db = await instance.database;
    final res = await db.rawQuery(
      "SELECT DISTINCT donor_id FROM transactions WHERE donor_id IS NOT NULL AND billing_month = ? AND type = 'income'",
      [yearMonth],
    );
    return res.map((e) => e['donor_id'] as int).toSet();
  }

  // --- Projects ---
  Future<List<ProjectModel>> getProjects() async {
    final db = await instance.database;
    final res = await db.query('projects', orderBy: 'id DESC');
    return res.map((e) => ProjectModel.fromMap(e)).toList();
  }

  Future<void> insertProject(ProjectModel project) async {
    final db = await instance.database;
    await db.insert('projects', project.toMap());
  }

  Future<void> toggleProjectStatus(int id, String currentStatus) async {
    final db = await instance.database;
    final newStatus = currentStatus == 'ongoing' ? 'completed' : 'ongoing';
    await db.update('projects', {'status': newStatus},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<double> getProjectTotalExpense(int projectId) async {
    final db = await instance.database;
    final res = await db.rawQuery(
      "SELECT COALESCE(SUM(amount), 0) as total FROM transactions WHERE project_id = ? AND type = 'expense'",
      [projectId],
    );
    return (res.first['total'] as num).toDouble();
  }

  Future<List<TransactionModel>> getProjectTransactions(int projectId) async {
    final db = await instance.database;
    final res = await db.query('transactions',
        where: 'project_id = ?',
        whereArgs: [projectId],
        orderBy: 'date DESC, id DESC');
    return res.map((e) => TransactionModel.fromMap(e)).toList();
  }

  // --- Transactions ---
  Future<int> insertTransaction(TransactionModel tx) async {
    final db = await instance.database;
    return await db.insert('transactions', tx.toMap());
  }

  Future<int> updateTransaction(TransactionModel tx) async {
    final db = await instance.database;
    return await db.update('transactions', tx.toMap(),
        where: 'id = ?', whereArgs: [tx.id]);
  }

  Future<int> deleteTransaction(int id) async {
    final db = await instance.database;
    return await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<TransactionModel>> getTransactions(
      {String? yearMonth, String? year, String? typeFilter, int? limit}) async {
    final db = await instance.database;
    String whereClause = '1=1';
    List<dynamic> args = [];

    if (yearMonth != null) {
      whereClause += " AND date LIKE ?";
      args.add('$yearMonth%');
    } else if (year != null) {
      whereClause += " AND date LIKE ?";
      args.add('$year%');
    }

    if (typeFilter != null && typeFilter != 'all') {
      whereClause += " AND type = ?";
      args.add(typeFilter);
    }

    final res = await db.query(
      'transactions',
      where: whereClause,
      whereArgs: args,
      orderBy: 'date DESC, id DESC',
      limit: limit,
    );
    return res.map((e) => TransactionModel.fromMap(e)).toList();
  }

  // --- নির্ভুল ব্যালেন্স হিসাবের লজিক ---
  Future<BalanceSummary> getBalanceSummary(String currentYearMonth) async {
    final db = await instance.database;
    final settings = await getSettings();

    final cashRes = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE 
          WHEN type='income' AND payment_mode='cash' THEN amount
          WHEN type='transfer' AND transfer_type='bank_to_cash' THEN amount
          ELSE 0 END), 0) as cash_in,
        COALESCE(SUM(CASE 
          WHEN type='expense' AND payment_mode='cash' THEN amount
          WHEN type='transfer' AND transfer_type='cash_to_bank' THEN amount
          ELSE 0 END), 0) as cash_out,
        COALESCE(SUM(CASE 
          WHEN type='income' AND payment_mode='bank' THEN amount
          WHEN type='transfer' AND transfer_type='cash_to_bank' THEN amount
          ELSE 0 END), 0) as bank_in,
        COALESCE(SUM(CASE 
          WHEN type='expense' AND payment_mode='bank' THEN amount
          WHEN type='transfer' AND transfer_type='bank_to_cash' THEN amount
          ELSE 0 END), 0) as bank_out
      FROM transactions
    ''');

    final row = cashRes.first;
    final cashIn = (row['cash_in'] as num).toDouble();
    final cashOut = (row['cash_out'] as num).toDouble();
    final bankIn = (row['bank_in'] as num).toDouble();
    final bankOut = (row['bank_out'] as num).toDouble();

    final currentCash = settings.openingCash + cashIn - cashOut;
    final currentBank = settings.openingBank + bankIn - bankOut;

    final monthRes = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN type='income' THEN amount ELSE 0 END), 0) as m_inc,
        COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END), 0) as m_exp
      FROM transactions
      WHERE date LIKE ?
    ''', ['$currentYearMonth%']);

    final mRow = monthRes.first;
    return BalanceSummary(
      cashInHand: currentCash,
      bankBalance: currentBank,
      totalBalance: currentCash + currentBank,
      monthIncome: (mRow['m_inc'] as num).toDouble(),
      monthExpense: (mRow['m_exp'] as num).toDouble(),
    );
  }
}

// --- বাংলা সংখ্যা ও টাকা ফরম্যাট হেল্পার ---
String toBnDigits(String input) {
  const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
  var result = input;
  for (int i = 0; i < 10; i++) {
    result = result.replaceAll(en[i], bn[i]);
  }
  return result;
}

String formatBDT(double amount) {
  final isNeg = amount < 0;
  final intVal = amount.abs().round().toString();
  String formatted = '';
  if (intVal.length <= 3) {
    formatted = intVal;
  } else {
    final last3 = intVal.substring(intVal.length - 3);
    var rest = intVal.substring(0, intVal.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    formatted = '${parts.join(',')},$last3';
  }
  return '${isNeg ? '-' : ''}৳ ${toBnDigits(formatted)}';
}

String formatDateBn(String yyyyMmDd) {
  final parts = yyyyMmDd.split('-');
  if (parts.length != 3) return yyyyMmDd;
  return toBnDigits('${parts[2]}/${parts[1]}/${parts[0]}');
}

String getMonthNameBn(int month) {
  const months = [
    'জানুয়ারি',
    'ফেব্রুয়ারি',
    'মার্চ',
    'এপ্রিল',
    'মে',
    'জুন',
    'জুলাই',
    'আগস্ট',
    'সেপ্টেম্বর',
    'অক্টোবর',
    'নভেম্বর',
    'ডিসেম্বর'
  ];
  return months[month - 1];
}
