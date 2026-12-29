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
      title: 'Rekap Penjualan Pulsa',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF16324F)),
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
  static const String _queueKey = 'pending_transaksi_queue_v1';
  static const String _historyKey = 'local_transaksi_history_v1';

  int _tabIndex = 0;
  bool _isCloudOk = false;
  List<Map<String, dynamic>> _riwayat = [];
  List<Map<String, dynamic>> _antreanPending = [];

  @override
  void initState() {
    super.initState();
    _isCloudOk = widget.supabaseReady;
    _muatDataLokal();
    if (_isCloudOk) {
      _sinkronkanAntrean();
    }
  }

  Future<void> _muatDataLokal() async {
    final prefs = await SharedPreferences.getInstance();
    final rawHist = prefs.getStringList(_historyKey) ?? [];
    final rawQueue = prefs.getStringList(_queueKey) ?? [];

    setState(() {
      _riwayat = rawHist
          .map((e) => Map<String, dynamic>.from(jsonDecode(e) as Map))
          .toList();
      _antreanPending = rawQueue
          .map((e) => Map<String, dynamic>.from(jsonDecode(e) as Map))
          .toList();
    });
  }

  Future<void> _simpanDataLokal() async {
    final prefs = await SharedPreferences.getInstance();
    final histJson = _riwayat.map((e) => jsonEncode(e)).toList();
    final queueJson = _antreanPending.map((e) => jsonEncode(e)).toList();
    await prefs.setStringList(_historyKey, histJson);
    await prefs.setStringList(_queueKey, queueJson);
  }

  Future<void> _sinkronkanAntrean() async {
    if (!widget.supabaseReady) {
      setState(() => _isCloudOk = false);
      return;
    }

    final client = Supabase.instance.client;
    final sisa = >[];
    bool semuaBerhasil = true;
    String lastErr = '';

    const allowedKeys = {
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

    for (final item in _antreanPending) {
      try {
        final payload = <String, dynamic>{
          for (final e in item.entries)
            if (allowedKeys.contains(e.key)) e.key: e.value,
        };
        final rawTgl = (payload['tanggal'] ?? '').toString().trim();
        final parts = rawTgl.split('/');
        if (parts.length == 3 && parts[0].length <= 2 && parts[2].length == 4) {
          payload['tanggal'] =
              '${parts[2]}-${parts[1].padLeft(2, '0')}-${parts[0].padLeft(2, '0')}';
        }
        await client.from('transaksi').upsert(payload, onConflict: 'client_id');
      } catch (e) {
        lastErr = e.toString();
        sisa.add(item);
        semuaBerhasil = false;
      }
    }

    setState(() {
      _antreanPending = sisa;
      _isCloudOk = semuaBerhasil;
    });
    await _simpanDataLokal();

    if (!mounted) return;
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

    setState(() {
      _antreanPending = sisa;
      _isCloudOk = semuaBerhasil;
    });
    await _simpanDataLokal();

    if (!mounted) return;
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

  Future<void> _handleSimpanStruk(Map<String, dynamic> payload) async {
    final item = {
      ...payload,
      'client_id': DateTime.now().microsecondsSinceEpoch.toString(),
    };

    setState(() {
      _riwayat.insert(0, item);
      _antreanPending.add(item);
    });
    await _simpanDataLokal();

    if (widget.supabaseReady) {
      await _sinkronkanAntrean();
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'STRUK TRANSAKSI',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Divider(),
            Text('Mode: ${item['mode']}'),
            Text('Produk: ${item['produk']}'),
            Text('Kanal: ${item['akun_server']} | Bayar: ${item['pembayaran']}'),
            Text('Harga Jual: Rp ${item['harga_jual']} | Laba: Rp ${item['laba']}'),
            Text('Status Sync: ${item['sync_status']}'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tutup'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      KasirTab(
        isCloudOk: _isCloudOk && _antreanPending.isEmpty,
        onSyncTap: _sinkronkanAntrean,
        onSimpanStruk: _handleSimpanStruk,
      ),
      ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _riwayat.length,
        itemBuilder: (_, i) {
          final r = _riwayat[i];
          return Card(
            child: ListTile(
              title: Text('${r['produk']} — Rp ${r['harga_jual']}'),
              subtitle: Text('${r['akun_server']} • ${r['pembayaran']}'),
              trailing: Text('Laba ${r['laba']}'),
            ),
          );
        },
      ),
      const Center(child: Text('Grafik & Rekap (segera)')),
      const Center(child: Text('Laba Mingguan (segera)')),
      const Center(child: Text('Harga & Data (segera)')),
    ];

    return Scaffold(
      body: SafeArea(child: pages[_tabIndex]),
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
