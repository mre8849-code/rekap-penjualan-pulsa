import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();

  static const String _dbName = 'pulsa_cashflow.db';
  static const int _dbVersion = 1;
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);
    _db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE accounts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        kind TEXT NOT NULL,
        opening_balance INTEGER NOT NULL,
        sort_order INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tx_date TEXT NOT NULL,
        title TEXT NOT NULL,
        account_id TEXT NOT NULL,
        tx_type TEXT NOT NULL,
        modal_out INTEGER NOT NULL DEFAULT 0,
        sell_in INTEGER NOT NULL DEFAULT 0,
        profit INTEGER NOT NULL DEFAULT 0,
        account_delta INTEGER NOT NULL DEFAULT 0,
        cash_delta INTEGER NOT NULL DEFAULT 0,
        week_key TEXT NOT NULL,
        FOREIGN KEY (account_id) REFERENCES accounts (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE weekly_savings (
        week_key TEXT PRIMARY KEY,
        label TEXT NOT NULL,
        target_ratio REAL NOT NULL DEFAULT 0.5,
        actual_deposit INTEGER NOT NULL DEFAULT 0,
        deposited_date TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE backups_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exported_date TEXT NOT NULL,
        file_name TEXT NOT NULL,
        asset_snapshot INTEGER NOT NULL
      )
    ''');

    // Saldo awal sesuai contoh: Total aset Rp 7.000.000
    final batch = db.batch();
    final initialAccounts = [
      {'id': 'pojok_bayar', 'name': 'Pojok Bayar', 'kind': 'app', 'opening_balance': 1000000, 'sort_order': 1},
      {'id': 'aemitra', 'name': 'AeMitra', 'kind': 'app', 'opening_balance': 1000000, 'sort_order': 2},
      {'id': 'brimo', 'name': 'BRImo', 'kind': 'bank', 'opening_balance': 1000000, 'sort_order': 3},
      {'id': 'seabank', 'name': 'SeaBank', 'kind': 'bank', 'opening_balance': 1000000, 'sort_order': 4},
      {'id': 'cash_drawer', 'name': 'Uang Laci', 'kind': 'cash', 'opening_balance': 3000000, 'sort_order': 5},
    ];
    for (final acc in initialAccounts) {
      batch.insert('accounts', acc);
    }

    // Contoh transaksi Senin, 29 Desember 2026 (selisih rekonsiliasi = 0)
    final sampleTx = [
      {
        'tx_date': '2026-12-29',
        'title': 'Pulsa 5rb',
        'account_id': 'pojok_bayar',
        'tx_type': 'sale',
        'modal_out': 5500,
        'sell_in': 7000,
        'profit': 1500,
        'account_delta': -5500,
        'cash_delta': 7000,
        'week_key': '2026-W53',
      },
      {
        'tx_date': '2026-12-29',
        'title': 'Token listrik 20rb',
        'account_id': 'aemitra',
        'tx_type': 'sale',
        'modal_out': 21500,
        'sell_in': 24000,
        'profit': 2500,
        'account_delta': -21500,
        'cash_delta': 24000,
        'week_key': '2026-W53',
      },
      {
        'tx_date': '2026-12-29',
        'title': 'Tarik tunai 100rb (admin 5rb)',
        'account_id': 'brimo',
        'tx_type': 'cash_withdrawal',
        'modal_out': 95000,
        'sell_in': 5000,
        'profit': 5000,
        'account_delta': 100000,
        'cash_delta': -95000,
        'week_key': '2026-W53',
      },
      {
        'tx_date': '2026-12-29',
        'title': 'Transfer bank BCA',
        'account_id': 'seabank',
        'tx_type': 'transfer_out',
        'modal_out': 100000,
        'sell_in': 105000,
        'profit': 5000,
        'account_delta': -100000,
        'cash_delta': 105000,
        'week_key': '2026-W53',
      },
    ];
    for (final tx in sampleTx) {
      batch.insert('transactions', tx);
    }

    batch.insert('weekly_savings', {
      'week_key': '2026-W53',
      'label': 'Minggu 5 Des 2026 (28–31 Des)',
      'target_ratio': 0.5,
      'actual_deposit': 0,
      'deposited_date': null,
    });

    await batch.commit(noResult: true);
  }
}
