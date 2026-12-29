import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';
import 'data/models.dart';
import 'data/repositories/cashflow_repo.dart';

final idrFormat = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PulsaCashflowApp());
}

class PulsaCashflowApp extends StatelessWidget {
  const PulsaCashflowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rekap Pulsa & Kas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1E3A5F),
        scaffoldBackgroundColor: const Color(0xFFF4F6F9),
      ),
      home: const LockGate(),
    );
  }
}

class LockGate extends StatefulWidget {
  const LockGate({super.key});

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> {
  final LocalAuthentication _auth = LocalAuthentication();
  bool _unlocked = false;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _tryUnlock();
  }

  Future<void> _tryUnlock() async {
    try {
      final canCheck = await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
      if (!canCheck) {
        setState(() {
          _unlocked = true;
          _checking = false;
        });
        return;
      }
      final ok = await _auth.authenticate(
        localizedReason: 'Buka kunci rekap penjualan pulsa pribadi',
        options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true),
      );
      setState(() {
        _unlocked = ok;
        _checking = false;
      });
    } catch (_) {
      setState(() {
        _unlocked = true;
        _checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_unlocked) {
      return Scaffold(
        body: Center(
          child: ElevatedButton.icon(
            onPressed: _tryUnlock,
            icon: const Icon(Icons.fingerprint),
            label: const Text('Buka dengan Biometrik / PIN'),
          ),
        ),
      );
    }
    return const MainShell();
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final CashflowRepository _repo = CashflowRepository();
  int _tabIndex = 0;
  CashflowSummary? _summary;
  List<TxItem> _txList = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final s = await _repo.getSummary();
    final t = await _repo.getTransactions();
    if (!mounted) return;
    setState(() {
      _summary = s;
      _txList = t;
    });
  }

  Future<void> _openAddTxSheet() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddTransactionSheet(repo: _repo),
    );
    if (added == true) {
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_summary == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final pages = [
      HomeTab(summary: _summary!, onAddTx: _openAddTxSheet, onRefresh: _reload),
      TransactionsTab(items: _txList, repo: _repo, onChanged: _reload),
      AccountsTab(summary: _summary!, repo: _repo, onChanged: _reload),
      SavingsBackupTab(summary: _summary!, repo: _repo),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rekap Pulsa & Kas'),
        backgroundColor: const Color(0xFF1E3A5F),
        foregroundColor: Colors.white,
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: pages[_tabIndex],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddTxSheet,
        backgroundColor: const Color(0xFF1E3A5F),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Transaksi'),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Rekap'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'Saldo'),
          NavigationDestination(icon: Icon(Icons.savings_outlined), selectedIcon: Icon(Icons.savings), label: 'Tabungan'),
        ],
      ),
    );
  }
}

class HomeTab extends StatelessWidget {
  final CashflowSummary summary;
  final VoidCallback onAddTx;
  final Future<void> Function() onRefresh;

  const HomeTab({super.key, required this.summary, required this.onAddTx, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final channels = summary.accounts.where((a) => a.id != 'cash_drawer').toList();

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: const Color(0xFF1E3A5F),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('TOTAL ASET BERJALAN', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 6),
                  Text(
                    idrFormat.format(summary.totalCurrent),
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Total Laba: ${idrFormat.format(summary.totalProfit)}', style: const TextStyle(color: Colors.white)),
                      Chip(
                        label: Text(summary.isBalanced ? 'KLOP (0)' : 'SELISIH ${summary.reconciliationDiff}'),
                        backgroundColor: summary.isBalanced ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Sorotan mencolok untuk Uang Laci
          Card(
            color: const Color(0xFFFEF3C7),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFFD97706), width: 2),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('TOTAL UANG LACI (TUNAI)', style: TextStyle(color: Color(0xFF92400E), fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text('Kas fisik siap rekonsiliasi', style: TextStyle(color: Color(0xFF92400E), fontSize: 12)),
                    ],
                  ),
                  Text(
                    idrFormat.format(summary.cashDrawerBalance),
                    style: const TextStyle(color: Color(0xFF92400E), fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Saldo Jalur', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 1.65,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: channels.length,
            itemBuilder: (_, i) {
              final acc = channels[i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(acc.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(idrFormat.format(acc.currentBalance), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class TransactionsTab extends StatelessWidget {
  final List<TxItem> items;
  final CashflowRepository repo;
  final Future<void> Function() onChanged;

  const TransactionsTab({super.key, required this.items, required this.repo, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Center(child: Text('Belum ada transaksi tercatat.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final tx = items[i];
        return Dismissible(
          key: ValueKey(tx.id ?? i),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 16),
            color: Colors.red.shade700,
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          onDismissed: (_) async {
            if (tx.id != null) {
              await repo.deleteTransaction(tx.id!);
              await onChanged();
            }
          },
          child: Card(
            child: ListTile(
              title: Text(tx.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${tx.txDate} • ${tx.accountId}'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('+${idrFormat.format(tx.profit)}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                  Text('Laci ${tx.cashDelta >= 0 ? '+' : ''}${idrFormat.format(tx.cashDelta)}', style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class AccountsTab extends StatelessWidget {
  final CashflowSummary summary;
  final CashflowRepository repo;
  final Future<void> Function() onChanged;

  const AccountsTab({super.key, required this.summary, required this.repo, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ...summary.accounts.map((acc) {
          final isCash = acc.id == 'cash_drawer';
          return Card(
            color: isCash ? const Color(0xFFFEF3C7) : null,
            child: ListTile(
              title: Text(acc.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Awal: ${idrFormat.format(acc.openingBalance)}'),
              trailing: Text(idrFormat.format(acc.currentBalance), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ),
          );
        }),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: const Text('Selisih Rekonsiliasi Aset'),
            trailing: Text(
              idrFormat.format(summary.reconciliationDiff),
              style: TextStyle(fontWeight: FontWeight.bold, color: summary.isBalanced ? Colors.green : Colors.red),
            ),
          ),
        ),
      ],
    );
  }
}

class SavingsBackupTab extends StatelessWidget {
  final CashflowSummary summary;
  final CashflowRepository repo;

  const SavingsBackupTab({super.key, required this.summary, required this.repo});

  @override
  Widget build(BuildContext context) {
    final target50 = (summary.totalProfit * 0.5).round();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Target Setoran Tabungan Mingguan (50%)', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(idrFormat.format(target50), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: () async {
            final file = await repo.exportBackupJson();
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup tersimpan: ${file.path}')));
          },
          icon: const Icon(Icons.download),
          label: const Text('Ekspor Backup JSON'),
        ),
      ],
    );
  }
}

class AddTransactionSheet extends StatefulWidget {
  final CashflowRepository repo;
  const AddTransactionSheet({super.key, required this.repo});

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  String _accountId = 'pojok_bayar';
  String _txType = 'sale';
  final _titleCtrl = TextEditingController();
  final _aCtrl = TextEditingController();
  final _bCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final isWithdraw = _txType == 'cash_withdrawal';
    return Padding(
      padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Input Transaksi Cepat', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _accountId,
            items: const [
              DropdownMenuItem(value: 'pojok_bayar', child: Text('Pojok Bayar')),
              DropdownMenuItem(value: 'aemitra', child: Text('AeMitra')),
              DropdownMenuItem(value: 'brimo', child: Text('BRImo')),
              DropdownMenuItem(value: 'seabank', child: Text('SeaBank')),
            ],
            onChanged: (v) => setState(() => _accountId = v ?? 'pojok_bayar'),
            decoration: const InputDecoration(labelText: 'Jalur'),
          ),
          DropdownButtonFormField<String>(
            value: _txType,
            items: const [
                  DropdownMenuItem(value: 'pulsa', child: Text('Pulsa')),
                  DropdownMenuItem(value: 'paket_data', child: Text('Paket data')),
                  DropdownMenuItem(value: 'token_listrik', child: Text('Token Listrik')),
                  DropdownMenuItem(value: 'tagihan_listrik', child: Text('Tagihan Listrik')),
                  DropdownMenuItem(value: 'ewallet', child: Text('E-Walet')),
                  DropdownMenuItem(value: 'transfer_bank', child: Text('Transfer Bank')),
                  DropdownMenuItem(value: 'bpjs', child: Text('Bpjs')),
                  DropdownMenuItem(value: 'tagihan_wifi', child: Text('Tagihan Wifi')),
                  DropdownMenuItem(value: 'tarik_tunai', child: Text('Tarik Tunai')),
                  DropdownMenuItem(value: 'bunga_seabank', child: Text('Bunga Seabank')),
                ],
            onChanged: (v) => setState(() => _txType = v ?? 'pulsa'),
            decoration: const InputDecoration(labelText: 'Jenis Transaksi'),
          ),
          TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Keterangan (mis. Pulsa 5rb)')),
          TextField(
            controller: _aCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: isWithdraw ? 'Nominal Tarik Tunai (masuk saldo)' : 'Modal / Keluar (Rp)'),
          ),
          if (_txType != 'bunga_seabank')
            TextField(
              controller: _bCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: isWithdraw ? 'Admin Tunai (Rp)' : 'Jual / Masuk (Rp)'),
            ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                final a = int.tryParse(_aCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                final b = int.tryParse(_bCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                final now = DateTime.now();
                final dateStr = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                await widget.repo.insertTransaction(
                  txDate: dateStr,
                  title: _titleCtrl.text.trim().isEmpty ? 'Transaksi' : _titleCtrl.text.trim(),
                  accountId: _accountId,
                  txType: _txType,
                  modalOrWithdraw: a,
                  sellOrAdmin: b,
                  weekKey: '2027-W01',
                );
                if (!context.mounted) return;
                Navigator.pop(context, true);
              },
              child: const Text('Simpan Transaksi'),
            ),
          ),
        ],
      ),
    );
  }
}
