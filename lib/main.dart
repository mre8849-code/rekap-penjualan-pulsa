import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/kasir_tab.dart';

const String _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const String _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  bool supabaseReady = false;

  if (_supabaseUrl.isNotEmpty && _supabaseAnonKey.isNotEmpty) {
    try {
      await Supabase.initialize(
        url: _supabaseUrl,
        anonKey: _supabaseAnonKey,
      );
      supabaseReady = true;
    } catch (_) {
      supabaseReady = false;
    }
  }

  runApp(RekapPulsaApp(supabaseReady: supabaseReady));
}

class RekapPulsaApp extends StatelessWidget {
  final bool supabaseReady;
  const RekapPulsaApp({super.key, required this.supabaseReady});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'REKAP PENJUALAN PULSA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF17375E)),
        useMaterial3: true,
      ),
      home: BerandaKasirPage(supabaseReady: supabaseReady),
    );
  }
}

class BerandaKasirPage extends StatefulWidget {
  final bool supabaseReady;
  const BerandaKasirPage({super.key, required this.supabaseReady});

  @override
  State<BerandaKasirPage> createState() => _BerandaKasirPageState();
}

class _BerandaKasirPageState extends State<BerandaKasirPage> {
  static const String _historyKey = 'riwayat_transaksi_v1';
  static const String _queueKey = 'antrean_pending_v1';
  static const Set<String> _allowedColumns = {
    'client_id',
    'mode',
    'operator',
    'produk',
    'modal',
    'harga_jual',
    'laba',
    'akun_server',
    'pembayaran',
    'tanggal',
  };

  int _tabIndex = 0;
  bool _isCloudOk = false;
  bool _isSyncing = false;
  List<Map<String, dynamic>> _riwayat = [];
  List<Map<String, dynamic>> _antreanPending = [];

  @override
  void initState() {
    super.initState();
    _muatDataLokal();
    if (widget.supabaseReady) {
      Future.microtask(() => _tarikRiwayatCloud(Supabase.instance.client));
    }
  }

  Future<void> _muatDataLokal() async {
    final prefs = await SharedPreferences.getInstance();
    final histList = prefs.getStringList(_historyKey) ?? [];
    final queueList = prefs.getStringList(_queueKey) ?? [];

    final loadedHist = <Map<String, dynamic>>[];
    for (final raw in histList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          loadedHist.add(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }

    final loadedQueue = <Map<String, dynamic>>[];
    for (final raw in queueList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          loadedQueue.add(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _riwayat = loadedHist;
      _antreanPending = loadedQueue;
      _isCloudOk = widget.supabaseReady && _antreanPending.isEmpty;
    });

    if (widget.supabaseReady && _antreanPending.isNotEmpty) {
      await _sinkronkanAntrean(showSnackbar: false);
    }
  }

  Future<void> _simpanDataLokal() async {
    final prefs = await SharedPreferences.getInstance();
    final histJson = _riwayat.map((e) => jsonEncode(e)).toList();
    final queueJson = _antreanPending.map((e) => jsonEncode(e)).toList();
    await prefs.setStringList(_historyKey, histJson);
    await prefs.setStringList(_queueKey, queueJson);
  }

  String _normalizeTanggal(dynamic raw) {
    final text = (raw ?? '').toString().trim();
    if (text.isEmpty) {
      final now = DateTime.now();
      return '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
    }
    final slashParts = text.split('/');
    if (slashParts.length == 3 &&
        slashParts[0].length <= 2 &&
        slashParts[2].length == 4) {
      return '${slashParts[2]}-'
          '${slashParts[1].padLeft(2, '0')}-'
          '${slashParts[0].padLeft(2, '0')}';
    }
    return text;
  }

  Future<void> _sinkronkanAntrean({bool showSnackbar = true}) async {
    if (_isSyncing) return;

    if (!widget.supabaseReady) {
      if (mounted) {
        setState(() => _isCloudOk = false);
      }
      return;
    }

    setState(() => _isSyncing = true);

    final client = Supabase.instance.client;
    final sisa = <Map<String, dynamic>>[];
    bool semuaBerhasil = true;
    String lastErr = '';

    for (final item in _antreanPending) {
      try {
        final payload = <String, dynamic>{
          for (final entry in item.entries)
            if (_allowedColumns.contains(entry.key)) entry.key: entry.value,
        };
        payload['tanggal'] = _normalizeTanggal(payload['tanggal']);

        await client
            .from('transaksi')
            .upsert(payload, onConflict: 'client_id');
      } catch (e) {
        lastErr = e.toString();
        sisa.add(item);
        semuaBerhasil = false;
      }
    }

    if (!mounted) return;
    setState(() {
      _antreanPending = sisa;
      _isCloudOk = semuaBerhasil;
      _isSyncing = false;
    });
    await _simpanDataLokal();

    if (!mounted || !showSnackbar) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          semuaBerhasil
              ? 'Sinkronisasi Supabase selesai.'
              : 'Pending (${_antreanPending.length}): $lastErr',
        ),
      ),
    );
  }

      Future<String?> _tarikRiwayatCloud(SupabaseClient client) async {
      try {
        final rows = await client
            .from('transaksi')
            .select()
            .order('tanggal', ascending: false);

        final cloudList = (rows as List)
            .whereType()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        final byId = <String, Map<String, dynamic>>{};

        for (final row in cloudList) {
          final id = (row['client_id'] ?? '').toString().trim();
          final key = id.isNotEmpty ? id : 'cloud-${row['id'] ?? row.hashCode}';
          byId[key] = {
            ...row,
            'client_id': id.isNotEmpty ? id : key,
            'tanggal': _normalizeTanggal(row['tanggal']),
            'sync_status': 'Cloud OK',
          };
        }

        for (final local in _riwayat) {
          final id = (local['client_id'] ?? '').toString().trim();
          if (id.isEmpty) continue;
          final isPending = _antreanPending.any((p) => p['client_id'] == id);
          if (isPending || !byId.containsKey(id)) {
            byId[id] = {
              ...(byId[id] ?? <String, dynamic>{}),
              ...local,
              'tanggal': _normalizeTanggal(local['tanggal']),
              'sync_status': isPending ? 'Pending' : 'Cloud OK',
            };
          }
        }

        final merged = byId.values.toList()
          ..sort((a, b) => (b['tanggal'] ?? '')
              .toString()
              .compareTo((a['tanggal'] ?? '').toString()));

        if (!mounted) return null;
        setState(() {
          _riwayat = merged;
        });
        await _simpanDataLokal();
        return null;
      } catch (e) {
        return e.toString();
      }
    }

    Future<void> _handleSimpanStruk(Map<String, dynamic> payload) async {
    final now = DateTime.now();
    final clientId = (payload['client_id'] ?? '').toString().trim().isNotEmpty
        ? payload['client_id'].toString().trim()
        : 'trx-${now.microsecondsSinceEpoch}';

    final item = <String, dynamic>{
      ...payload,
      'client_id': clientId,
      'tanggal': _normalizeTanggal(payload['tanggal']),
      'sync_status': 'Pending',
    };

    setState(() {
      _riwayat.insert(0, item);
      _antreanPending.add(Map<String, dynamic>.from(item));
      _isCloudOk = false;
    });
    await _simpanDataLokal();

    if (widget.supabaseReady) {
      await _sinkronkanAntrean(showSnackbar: false);
    }

    if (!mounted) return;
    final stillPending = _antreanPending.any((e) => e['client_id'] == clientId);
    if (!stillPending) {
      setState(() {
        for (final row in _riwayat) {
          if (row['client_id'] == clientId) {
            row['sync_status'] = 'Cloud OK';
          }
        }
      });
      await _simpanDataLokal();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      KasirTab(
        isCloudOk: _isCloudOk,
        onSyncTap: () {
          if (!_isSyncing) {
            _sinkronkanAntrean();
          }
        },
        onSimpanStruk: _handleSimpanStruk,
      ),
      _TabPlaceholder(judul: 'Riwayat', riwayat: _riwayat),
      _TabPlaceholder(judul: 'Grafik', riwayat: _riwayat),
      _TabPlaceholder(judul: 'Laba', riwayat: _riwayat),
      _TabPlaceholder(judul: 'Harga', riwayat: _riwayat),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF17375E),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'REKAP PENJUALAN PULSA',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              'Status Sync: ${_antreanPending.isEmpty ? 'Cloud OK' : 'Pending (${_antreanPending.length})'}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _isSyncing ? null : () => _sinkronkanAntrean(),
            icon: Icon(_isSyncing ? Icons.hourglass_top : Icons.sync),
            tooltip: 'Sinkronkan ke Supabase',
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              label: Text(_isCloudOk ? 'Cloud OK' : 'Pending'),
              backgroundColor:
                  _isCloudOk ? Colors.green.shade100 : Colors.amber.shade200,
            ),
          ),
        ],
      ),
      body: pages[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.point_of_sale), label: 'Kasir'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Riwayat'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Grafik'),
          NavigationDestination(icon: Icon(Icons.savings), label: 'Laba'),
          NavigationDestination(icon: Icon(Icons.sell), label: 'Harga'),
        ],
      ),
    );
  }
}

class _TabPlaceholder extends StatelessWidget {
  final String judul;
  final List<Map<String, dynamic>> riwayat;
  const _TabPlaceholder({required this.judul, required this.riwayat});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('$judul (${riwayat.length} transaksi)'),
    );
  }
}
