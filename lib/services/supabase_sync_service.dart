import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseSyncService {
  SupabaseSyncService({
    required SupabaseClient client,
    required Database localDb,
    required this.deviceId,
    required this.deviceLabel,
  })  : _client = client,
        _db = localDb;

  final SupabaseClient _client;
  final Database _db;
  final String deviceId;
  final String deviceLabel;

  static const _kLastPullKey = 'last_pulled_updated_at';

  Future<void> registerDevice({String cashDrawerId = 'cash_drawer'}) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _client.from('devices').upsert({
      'device_id': deviceId,
      'label': deviceLabel,
      'cash_drawer_id': cashDrawerId,
      'updated_at': nowIso,
    }, onConflict: 'device_id');
  }

  Future<void> pushPendingChanges() async {
    final pendingAccounts = await _db.query(
      'accounts',
      where: 'device_id = ? AND is_synced = 0',
      whereArgs: [deviceId],
    );

    if (pendingAccounts.isNotEmpty) {
      final payload = pendingAccounts.map((row) {
        return {
          'device_id': deviceId,
          'account_id': row['account_id'],
          'name': row['name'],
          'opening_balance': row['opening_balance'] ?? 0,
          'updated_at':
              row['updated_at'] ?? DateTime.now().toUtc().toIso8601String(),
        };
      }).toList();

      await _client
          .from('accounts')
          .upsert(payload, onConflict: 'device_id,account_id');

      final ids = pendingAccounts.map((e) => e['account_id']).toList();
      final placeholders = List.filled(ids.length, '?').join(',');
      await _db.rawUpdate(
        'UPDATE accounts SET is_synced = 1 WHERE device_id = ? AND account_id IN ($placeholders)',
        [deviceId, ...ids],
      );
    }

    final pendingTx = await _db.query(
      'transactions',
      where: 'device_id = ? AND is_synced = 0',
      whereArgs: [deviceId],
    );

    if (pendingTx.isNotEmpty) {
      final payload = pendingTx.map((row) {
        return {
          'id': row['id'],
          'device_id': deviceId,
          'tx_date': row['tx_date'],
          'title': row['title'],
          'account_id': row['account_id'],
          'tx_type': row['tx_type'],
          'modal_out': row['modal_out'] ?? 0,
          'sell_in': row['sell_in'] ?? 0,
          'account_delta': row['account_delta'] ?? 0,
          'cash_delta': row['cash_delta'] ?? 0,
          'profit': row['profit'] ?? 0,
          'week_key': row['week_key'],
          'updated_at':
              row['updated_at'] ?? DateTime.now().toUtc().toIso8601String(),
          'deleted_at': row['deleted_at'],
        };
      }).toList();

      await _client.from('transactions').upsert(payload, onConflict: 'id');

      final txIds = pendingTx.map((e) => e['id']).toList();
      final placeholders = List.filled(txIds.length, '?').join(',');
      await _db.rawUpdate(
        'UPDATE transactions SET is_synced = 1 WHERE id IN ($placeholders)',
        txIds,
      );
    }
  }

  Future<void> pullRemoteChanges() async {
    final lastPulled = await _getLastPulledAt();

    var accountQuery = _client.from('accounts').select();
    if (lastPulled != null) {
      accountQuery = accountQuery.gt('updated_at', lastPulled);
    }
    final remoteAccounts =
        await accountQuery.order('updated_at', ascending: true);

    var txQuery = _client.from('transactions').select();
    if (lastPulled != null) {
      txQuery = txQuery.gt('updated_at', lastPulled);
    }
    final remoteTx = await txQuery.order('updated_at', ascending: true);

    String? maxUpdatedAt = lastPulled;

    await _db.transaction((txn) async {
      for (final item in remoteAccounts) {
        final updatedAt = item['updated_at']?.toString();
        if (updatedAt != null &&
            (maxUpdatedAt == null || updatedAt.compareTo(maxUpdatedAt!) > 0)) {
          maxUpdatedAt = updatedAt;
        }

        await txn.insert(
          'accounts',
          {
            'device_id': item['device_id'],
            'account_id': item['account_id'],
            'name': item['name'],
            'opening_balance': item['opening_balance'] ?? 0,
            'updated_at': updatedAt,
            'is_synced': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final item in remoteTx) {
        final updatedAt = item['updated_at']?.toString();
        if (updatedAt != null &&
            (maxUpdatedAt == null || updatedAt.compareTo(maxUpdatedAt!) > 0)) {
          maxUpdatedAt = updatedAt;
        }

        await txn.insert(
          'transactions',
          {
            'id': item['id'],
            'device_id': item['device_id'],
            'tx_date': item['tx_date'],
            'title': item['title'],
            'account_id': item['account_id'],
            'tx_type': item['tx_type'],
            'modal_out': item['modal_out'] ?? 0,
            'sell_in': item['sell_in'] ?? 0,
            'account_delta': item['account_delta'] ?? 0,
            'cash_delta': item['cash_delta'] ?? 0,
            'profit': item['profit'] ?? 0,
            'week_key': item['week_key'],
            'updated_at': updatedAt,
            'deleted_at': item['deleted_at'],
            'is_synced': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });

    if (maxUpdatedAt != null) {
      await _saveLastPulledAt(maxUpdatedAt!);
    }
  }

  Future<void> syncNow() async {
    await registerDevice();
    await pushPendingChanges();
    await pullRemoteChanges();
  }

  Future<String?> _getLastPulledAt() async {
    final rows = await _db.query(
      'sync_meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [_kLastPullKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> _saveLastPulledAt(String isoTimestamp) async {
    await _db.insert(
      'sync_meta',
      {'key': _kLastPullKey, 'value': isoTimestamp},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
