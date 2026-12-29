import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../db_helper.dart';
import '../models.dart';

class CashflowRepository {
  final DbHelper _dbHelper = DbHelper.instance;

  Future<CashflowSummary> getSummary() async {
    final Database db = await _dbHelper.database;

    final rows = await db.rawQuery('''
      SELECT
        a.id,
        a.name,
        a.kind,
        a.opening_balance,
        a.sort_order,
        a.opening_balance + COALESCE(SUM(
          CASE WHEN t.account_id = a.id THEN t.account_delta ELSE 0 END
          + CASE WHEN a.id = 'cash_drawer' THEN t.cash_delta ELSE 0 END
        ), 0) AS current_balance
      FROM accounts a
      LEFT JOIN transactions t ON 1=1
      GROUP BY a.id, a.name, a.kind, a.opening_balance, a.sort_order
      ORDER BY a.sort_order ASC
    ''');

    final accounts = rows
        .map((r) => AccountBalance(
              id: r['id'] as String,
              name: r['name'] as String,
              kind: r['kind'] as String,
              openingBalance: (r['opening_balance'] as num).toInt(),
              currentBalance: (r['current_balance'] as num).toInt(),
              sortOrder: (r['sort_order'] as num).toInt(),
            ))
        .toList();

    final profitRes = await db.rawQuery('SELECT COALESCE(SUM(profit), 0) AS total_profit FROM transactions');
    final totalProfit = (profitRes.first['total_profit'] as num).toInt();

    final totalOpening = accounts.fold<int>(0, (sum, a) => sum + a.openingBalance);
    final totalCurrent = accounts.fold<int>(0, (sum, a) => sum + a.currentBalance);
    final diff = totalCurrent - (totalOpening + totalProfit);

    final cashDrawer = accounts.firstWhere(
      (a) => a.id == 'cash_drawer',
      orElse: () => accounts.last,
    );

    return CashflowSummary(
      accounts: accounts,
      totalOpening: totalOpening,
      totalCurrent: totalCurrent,
      totalProfit: totalProfit,
      reconciliationDiff: diff,
      cashDrawerBalance: cashDrawer.currentBalance,
    );
  }

  Future<List<TxItem>> getTransactions({String? accountId}) async {
    final Database db = await _dbHelper.database;
    final rows = accountId == null || accountId == 'all'
        ? await db.query('transactions', orderBy: 'tx_date DESC, id DESC')
        : await db.query(
            'transactions',
            where: 'account_id = ?',
            whereArgs: [accountId],
            orderBy: 'tx_date DESC, id DESC',
          );

    return rows
        .map((r) => TxItem(
              id: (r['id'] as num).toInt(),
              txDate: r['tx_date'] as String,
              title: r['title'] as String,
              accountId: r['account_id'] as String,
              txType: r['tx_type'] as String,
              modalOut: (r['modal_out'] as num).toInt(),
              sellIn: (r['sell_in'] as num).toInt(),
              profit: (r['profit'] as num).toInt(),
              accountDelta: (r['account_delta'] as num).toInt(),
              cashDelta: (r['cash_delta'] as num).toInt(),
              weekKey: r['week_key'] as String,
            ))
        .toList();
  }

  Future<void> insertTransaction({
    required String txDate,
    required String title,
    required String accountId,
    required String txType,
    required int modalOrWithdraw,
    required int sellOrAdmin,
    required String weekKey,
  }) async {
    final Database db = await _dbHelper.database;

    int modalOut = modalOrWithdraw;
    int sellIn = sellOrAdmin;
    int profit;
    int accountDelta;
    int cashDelta;

    if (txType == 'tarik_tunai') {
      // Tarik tunai: saldo jalur bertambah nominal penuh, laci berkurang bersih (nominal - admin)
      final nominal = modalOrWithdraw;
      final admin = sellOrAdmin;
      accountDelta = nominal;
      cashDelta = -(nominal - admin);
      profit = admin;
    } else if (txType == 'bunga_seabank') {
      // Bunga SeaBank: saldo jalur bertambah, laci tidak berubah, laba masuk penuh
      final bunga = modalOrWithdraw > 0 ? modalOrWithdraw : sellOrAdmin;
      modalOut = 0;
      sellIn = bunga;
      accountDelta = bunga;
      cashDelta = 0;
      profit = bunga;
    } else {
      // Pulsa, Paket data, Token Listrik, Tagihan Listrik, E-Walet, Transfer Bank, Bpjs, Tagihan Wifi
      accountDelta = -modalOut;
      cashDelta = sellIn;
      profit = sellIn - modalOut;
    }

    final item = TxItem(
      txDate: txDate,
      title: title,
      accountId: accountId,
      txType: txType,
      modalOut: modalOut,
      sellIn: sellIn,
      profit: profit,
      accountDelta: accountDelta,
      cashDelta: cashDelta,
      weekKey: weekKey,
    );

    await db.insert('transactions', item.toMap());
  }

  Future<void> deleteTransaction(int id) async {
    final Database db = await _dbHelper.database;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> updateTransaction({
    required int id,
    required String txDate,
    required String title,
    required String accountId,
    required String txType,
    required int modalOrWithdraw,
    required int sellOrAdmin,
    required String weekKey,
  }) async {
    final Database db = await _dbHelper.database;

    int modalOut = modalOrWithdraw;
    int sellIn = sellOrAdmin;
    int profit;
    int accountDelta;
    int cashDelta;

    if (txType == 'tarik_tunai') {
      final nominal = modalOrWithdraw;
      final admin = sellOrAdmin;
      accountDelta = nominal;
      cashDelta = -(nominal - admin);
      profit = admin;
    } else if (txType == 'bunga_seabank') {
      final bunga = modalOrWithdraw > 0 ? modalOrWithdraw : sellOrAdmin;
      modalOut = 0;
      sellIn = bunga;
      accountDelta = bunga;
      cashDelta = 0;
      profit = bunga;
    } else {
      accountDelta = -modalOut;
      cashDelta = sellIn;
      profit = sellIn - modalOut;
    }

    final item = TxItem(
      id: id,
      txDate: txDate,
      title: title,
      accountId: accountId,
      txType: txType,
      modalOut: modalOut,
      sellIn: sellIn,
      profit: profit,
      accountDelta: accountDelta,
      cashDelta: cashDelta,
      weekKey: weekKey,
    );

    await db.update(
      'transactions',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateOpeningBalance(String accountId, int newOpening) async {
    final Database db = await _dbHelper.database;
    await db.update(
      'accounts',
      {'opening_balance': newOpening},
      where: 'id = ?',
      whereArgs: [accountId],
    );
  }

  Future<File> exportBackupJson() async {
    final Database db = await _dbHelper.database;
    final accounts = await db.query('accounts', orderBy: 'sort_order ASC');
    final transactions = await db.query('transactions', orderBy: 'id ASC');
    final summary = await getSummary();

    final payload = {
      'exported_at': DateTime.now().toIso8601String(),
      'total_asset_snapshot': summary.totalCurrent,
      'reconciliation_diff': summary.reconciliationDiff,
      'accounts': accounts,
      'transactions': transactions,
    };

    final dir = await getApplicationDocumentsDirectory();
    final fileName = 'backup_pulsa_${DateTime.now().toIso8601String().substring(0, 10)}.json';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(payload));

    await db.insert('backups_log', {
      'exported_date': DateTime.now().toIso8601String().substring(0, 10),
      'file_name': fileName,
      'asset_snapshot': summary.totalCurrent,
    });

    return file;
  }
}
