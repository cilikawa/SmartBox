import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  static Database? _database;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = await getDatabasesPath();
    path = join(path, 'medicine_database.db');
    return await openDatabase(
      path,
      version: 5,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute(
      """
      CREATE TABLE medicines(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        person TEXT,
        dose TEXT,
        times TEXT,
        remark TEXT,
        freq_days TEXT,
        auto_check INTEGER,
        remind_type TEXT,
        start_date TEXT,
        end_date TEXT,
        expire_date TEXT,
        only_record INTEGER,
        remain TEXT,
        created_at TEXT,
        image_path TEXT
      )
      """,
    );
    await db.execute(
      """
      CREATE TABLE user(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        displayName TEXT,
        avatarUri TEXT,
        hasBox INTEGER DEFAULT 0
      )
      """,
    );
    await db.execute(
      """
      CREATE TABLE medicine_records(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER,
        dose TEXT,
        taken_at TEXT,
        FOREIGN KEY (medicine_id) REFERENCES medicines (id)
      )
      """,
    );
    
    // 创建药盒数据历史表
    await db.execute(
      """
      CREATE TABLE box_data_history(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_name TEXT,
        quantity INTEGER,
        recorded_at TEXT
      )
      """,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add hasBox column to user table
      await db.execute("ALTER TABLE user ADD COLUMN hasBox INTEGER DEFAULT 0");
    }
    if (oldVersion < 3) {
      // Add medicine_records table
      await db.execute(
        """
        CREATE TABLE medicine_records(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          medicine_id INTEGER,
          dose TEXT,
          taken_at TEXT,
          FOREIGN KEY (medicine_id) REFERENCES medicines (id)
        )
        """,
      );
    }
    if (oldVersion < 4) {
      // Add image_path column to medicines table
      await db.execute("ALTER TABLE medicines ADD COLUMN image_path TEXT");
    }
    if (oldVersion < 5) {
      // Add box_data_history table
      await db.execute(
        """
        CREATE TABLE box_data_history(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          medicine_name TEXT,
          quantity INTEGER,
          recorded_at TEXT
        )
        """,
      );
    }
  }

  Future<int> insertMedicine(Map<String, dynamic> medicine) async {
    Database db = await database;
    return await db.insert('medicines', medicine);
  }

  Future<List<Map<String, dynamic>>> getMedicines() async {
    Database db = await database;
    return await db.query('medicines');
  }

  Future<int> deleteMedicine(int id) async {
    Database db = await database;
    return await db.delete(
      'medicines',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> insertUser(Map<String, dynamic> user) async {
    Database db = await database;
    await deleteAllUsers(); // Ensure only one user exists
    return await db.insert('user', user);
  }

  Future<Map<String, dynamic>?> getUser() async {
    Database db = await database;
    final List<Map<String, dynamic>> result = await db.query('user', limit: 1);
    if (result.isNotEmpty) {
      return result.first;
    }
    return null;
  }

  Future<int> deleteAllUsers() async {
    Database db = await database;
    return await db.delete('user');
  }

  Future<void> updateUserHasBox(bool hasBox) async {
    Database db = await database;
    await db.update(
      'user',
      {'hasBox': hasBox ? 1 : 0},
      where: 'id IS NOT NULL', // Update all users (though we maintain only one)
    );
  }

  // 用药记录相关方法
  Future<int> insertMedicineRecord(Map<String, dynamic> record) async {
    Database db = await database;
    return await db.insert('medicine_records', record);
  }

  Future<List<Map<String, dynamic>>> getMedicineRecords(int medicineId) async {
    Database db = await database;
    return await db.query(
      'medicine_records',
      where: 'medicine_id = ?',
      whereArgs: [medicineId],
      orderBy: 'taken_at DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getAllMedicineRecords() async {
    Database db = await database;
    return await db.rawQuery(
      '''
      SELECT mr.*, m.name as medicine_name 
      FROM medicine_records mr 
      LEFT JOIN medicines m ON mr.medicine_id = m.id 
      ORDER BY mr.taken_at DESC
      ''',
    );
  }

  // 药盒数据历史相关方法
  Future<int> insertBoxDataHistory(Map<String, dynamic> boxData) async {
    Database db = await database;
    return await db.insert('box_data_history', boxData);
  }

  Future<Map<String, dynamic>?> getLatestBoxData(String medicineName) async {
    Database db = await database;
    final result = await db.query(
      'box_data_history',
      where: 'medicine_name = ?',
      whereArgs: [medicineName],
      orderBy: 'recorded_at DESC',
      limit: 1,
    );
    return result.isNotEmpty ? result.first : null;
  }

  Future<List<Map<String, dynamic>>> getAllBoxDataHistory() async {
    Database db = await database;
    return await db.query(
      'box_data_history',
      orderBy: 'recorded_at DESC',
    );
  }

  Future<void> updateBoxDataHistory(String medicineName, int quantity) async {
    Database db = await database;
    await db.insert(
      'box_data_history',
      {
        'medicine_name': medicineName,
        'quantity': quantity,
        'recorded_at': DateTime.now().toIso8601String(),
      },
    );
  }

  Future<Map<String, int>> getLatestBoxDataSnapshot() async {
    Database db = await database;
    final result = await db.rawQuery(
      '''
      SELECT medicine_name, quantity 
      FROM box_data_history 
      WHERE recorded_at = (
        SELECT MAX(recorded_at) 
        FROM box_data_history 
        WHERE medicine_name = box_data_history.medicine_name
      )
      ''',
    );
    
    final Map<String, int> snapshot = {};
    for (var row in result) {
      snapshot[row['medicine_name'] as String] = row['quantity'] as int;
    }
    return snapshot;
  }

  // 根据药品名称获取剂量信息
  Future<Map<String, dynamic>?> getMedicineDoseByName(String medicineName) async {
    Database db = await database;
    final result = await db.query(
      'medicines',
      where: 'name = ?',
      whereArgs: [medicineName],
      limit: 1,
    );
    return result.isNotEmpty ? result.first : null;
  }

  // 更新药品剂量信息
  Future<void> updateMedicineDose(String medicineName, int dose) async {
    Database db = await database;
    await db.update(
      'medicines',
      {
        'dose': '1片', // 默认剂量
        'times': List.generate(dose, (index) => '${index + 1}').join(','),
      },
      where: 'name = ?',
      whereArgs: [medicineName],
    );
  }
} 