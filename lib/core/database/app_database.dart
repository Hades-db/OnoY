import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase({this.fileName = 'onoy.db'});

  static const version = 5;

  static final AppDatabase instance = AppDatabase();

  final String fileName;

  Future<Database>? _database;

  Future<Database> get database async {
    final current = _database;
    if (current != null) return current;

    final opening = _openDatabase();
    _database = opening;
    try {
      return await opening;
    } on Object {
      _database = null;
      rethrow;
    }
  }

  /// Удаляет файл базы. При следующем обращении создастся пустая.
  Future<void> erase() async {
    final current = _database;
    _database = null;
    if (current != null) await (await current).close();
    await deleteDatabase(join(await getDatabasesPath(), fileName));
  }

  Future<Database> _openDatabase() async {
    final databasePath = join(await getDatabasesPath(), fileName);

    return openDatabase(
      databasePath,
      version: version,
      // Во время обновления внешние ключи выключены: иначе замена таблицы
      // utility_accounts удалила бы вслед за ней начисления и показания.
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = OFF');
      },
      onOpen: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE properties (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            address TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL
          )
        ''');
        await _createUtilityAccountsTable(database, 'utility_accounts');
        await _createBillingTables(database);
        await _createMoneyAccountsTable(database);
        await _createSettingsTable(database);
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createBillingTables(database);
        if (oldVersion < 3) await _createMoneyAccountsTable(database);
        if (oldVersion < 4) await _createSettingsTable(database);
        if (oldVersion < 5) await _upgradeUtilityAccounts(database, oldVersion);
      },
    );
  }

  static Future<void> _createUtilityAccountsTable(
    Database database,
    String name,
  ) async {
    // Новые столбцы необязательны, чтобы подходили и копии из старых версий.
    // Тариф — в долях сома, см. Tariff. fixed_next — месяц, за который ещё не
    // создано постоянное начисление.
    await database.execute('''
      CREATE TABLE $name (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        property_id INTEGER NOT NULL,
        service_type TEXT NOT NULL,
        provider TEXT NOT NULL,
        account_number TEXT NOT NULL,
        title TEXT NOT NULL DEFAULT '',
        has_meter INTEGER NOT NULL DEFAULT 1,
        tariff INTEGER,
        tariff_limit REAL,
        tariff_over INTEGER,
        fixed_amount INTEGER,
        fixed_next TEXT,
        FOREIGN KEY (property_id) REFERENCES properties (id)
          ON DELETE CASCADE
      )
    ''');
  }

  /// Версия 5: сроки оплаты, тарифы и несколько счетов одной услуги. Условие
  /// UNIQUE из SQLite не убрать, поэтому таблица создаётся заново.
  static Future<void> _upgradeUtilityAccounts(
    Database database,
    int oldVersion,
  ) async {
    await _createUtilityAccountsTable(database, 'utility_accounts_new');
    const columns = 'id, property_id, service_type, provider, account_number';
    await database.execute(
      'INSERT INTO utility_accounts_new ($columns) '
      'SELECT $columns FROM utility_accounts',
    );
    await database.execute('DROP TABLE utility_accounts');
    await database.execute(
      'ALTER TABLE utility_accounts_new RENAME TO utility_accounts',
    );
    // В базе версии 1 таблицу начислений только что создали уже со сроком.
    if (oldVersion >= 2) {
      await database.execute('ALTER TABLE bills ADD COLUMN due_date TEXT');
    }
  }

  static Future<void> _createBillingTables(Database database) async {
    // Суммы хранятся в тыйынах; paid_at IS NULL — начисление не оплачено.
    await database.execute('''
      CREATE TABLE bills (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        utility_account_id INTEGER NOT NULL,
        amount INTEGER NOT NULL CHECK (amount > 0),
        period TEXT NOT NULL,
        due_date TEXT,
        created_at TEXT NOT NULL,
        paid_at TEXT,
        FOREIGN KEY (utility_account_id) REFERENCES utility_accounts (id)
          ON DELETE CASCADE
      )
    ''');
    await database.execute('''
      CREATE TABLE meter_readings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        utility_account_id INTEGER NOT NULL,
        value REAL NOT NULL CHECK (value >= 0),
        taken_at TEXT NOT NULL,
        FOREIGN KEY (utility_account_id) REFERENCES utility_accounts (id)
          ON DELETE CASCADE
      )
    ''');
  }

  /// Настройки, в которых нет ничего секретного, например тема.
  static Future<void> _createSettingsTable(Database database) =>
      database.execute(
        'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
      );

  static Future<void> _createMoneyAccountsTable(Database database) async {
    // Полных номеров здесь нет: они лежат в защищённом хранилище.
    // AUTOINCREMENT не даёт новому счёту получить id удалённого.
    await database.execute('''
      CREATE TABLE money_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        name TEXT NOT NULL,
        currency TEXT NOT NULL,
        balance INTEGER NOT NULL,
        network TEXT,
        is_credit INTEGER NOT NULL DEFAULT 0,
        number_tail TEXT,
        updated_at TEXT NOT NULL
      )
    ''');
  }
}
