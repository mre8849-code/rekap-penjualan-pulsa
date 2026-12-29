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

  Future<void> _openTxSheet({TxItem? initialTx}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddTransactionSheet(repo: _repo, initialTx: initialTx),
    );
    if (saved == true) {
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_summary == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final pages = [
      HomeTab(summary: _summary!, onAddTx: () => _openTxSheet(), onRefresh: _reload),
      TransactionsTab(
        items: _txList,
        repo: _repo,
        onChanged: _reload,
        onEditTx: (tx) => _openTxSheet(initialTx: tx),
      ),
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
        onPressed: () => _openTxSheet(),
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

class TransactionsTab extends StatefulWidget {
  final List<TxItem> items;
  final CashflowRepository repo;
  final Future<void> Function() onChanged;
  final Future<void> Function(TxItem tx)? onEditTx;
  final Future<void> Function(TxItem tx) onEditTx;

  const TransactionsTab({
    super.key,
    required this.items,
    required this.repo,
    required this.onChanged,
    required this.onEditTx,
  });

  @override
  State<TransactionsTab> createState() => _TransactionsTabState();
}

class _TransactionsTabState extends State<TransactionsTab> {
  String _selectedAccount = 'all';

  Future<void> _showTxActions(BuildContext context, TxItem tx) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit Transaksi'),
              onTap: () async {
                Navigator.pop(sheetCtx);
                await widget.onEditTx(tx);
              },
            ),
            if (tx.id != null)
              ListTile(
                leading: Icon(Icons.delete, color: Colors.red.shade700),
                title: Text('Hapus Transaksi', style: TextStyle(color: Colors.red.shade700)),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await widget.repo.deleteTransaction(tx.id!);
                  await widget.onChanged();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedAccount == 'all'
        ? widget.items
        : widget.items.where((t) => t.accountId == _selectedAccount).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedAccount,
                  decoration: const InputDecoration(
                    labelText: 'Filter Jalur',
                    isDense: true,
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Semua Jalur')),
                    DropdownMenuItem(value: 'pojok_bayar', child: Text('Pojok Bayar')),
                    DropdownMenuItem(value: 'aemitra', child: Text('AeMitra')),
                    DropdownMenuItem(value: 'brimo', child: Text('BRImo')),
                    DropdownMenuItem(value: 'seabank', child: Text('SeaBank')),
                    DropdownMenuItem(value: 'cash_drawer', child: Text('Uang Laci')),
                  ],
                  onChanged: (v) => setState(() => _selectedAccount = v ?? 'all'),
                ),
              ),
              const SizedBox(width: 10),
              Chip(label: Text('${filtered.length} tx')),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('Belum ada transaksi pada jalur ini.'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 84),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final tx = filtered[i];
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
                          await widget.repo.deleteTransaction(tx.id!);
                          await widget.onChanged();
                        }
                      },
                      child: Card(
                        child: ListTile(
                          onTap: () => widget.onEditTx(tx),
                          onTap: onEditTx == null ? null : () => onEditTx!(tx),
              title: Text(tx.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${tx.txDate} • ${tx.accountId}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('+${idrFormat.format(tx.profit)}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                                  Text('Laci ${tx.cashDelta >= 0 ? '+' : ''}${idrFormat.format(tx.cashDelta)}', style: const TextStyle(fontSize: 12)),
                                ],
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                tooltip: 'Edit',
                                onPressed: () => widget.onEditTx(tx),
                              ),
                              IconButton(
                                icon: const Icon(Icons.more_vert, size: 20),
                                onPressed: () => _showTxActions(context, tx),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class AccountsTab extends StatelessWidget {
  final CashflowSummary summary;
  final CashflowRepository repo;
  final Future<void> Function() onChanged;
  final Future<void> Function(TxItem tx)? onEditTx;

  const AccountsTab({super.key, required this.summary, required this.repo, required this.onChanged});

  Future<void> _editOpeningDialog(BuildContext context, AccountBalance acc) async {
    final ctrl = TextEditingController(text: acc.openingBalance.toString());
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Saldo Awal • ${acc.name}'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Saldo Awal (Rp)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (saved == true) {
      final parsed = int.tryParse(ctrl.text.replaceAll(RegExp(r'[^0-9-]'), '')) ?? acc.openingBalance;
      await repo.updateOpeningBalance(acc.id, parsed);
      await onChanged();
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
      children: [
        ...summary.accounts.map((acc) {
          final isCash = acc.id == 'cash_drawer';
          return Card(
            color: isCash ? const Color(0xFFFEF3C7) : null,
            shape: isCash
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFD97706), width: 1.5),
                  )
                : null,
            child: ListTile(
              onTap: () => _editOpeningDialog(context, acc),
              title: Text(
                acc.name,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isCash ? const Color(0xFF92400E) : null,
                ),
              ),
              subtitle: Text('Awal: ${idrFormat.format(acc.openingBalance)}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    idrFormat.format(acc.currentBalance),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: isCash ? const Color(0xFF92400E) : null,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.edit_outlined, size: 18),
                ],
              ),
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
  final TxItem? initialTx;

  const AddTransactionSheet({super.key, required this.repo, this.initialTx});

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  static const _validAccounts = {'pojok_bayar', 'aemitra', 'brimo', 'seabank'};
  static const _validTypes = {
    'pulsa',
    'paket_data',
    'token_listrik',
    'tagihan_listrik',
    'ewallet',
    'transfer_bank',
    'bpjs',
    'tagihan_wifi',
    'tarik_tunai',
    'bunga_seabank',
  };

  late String _accountId;
  late String _txType;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _aCtrl;
  late final TextEditingController _bCtrl;

  @override
  void initState() {
    super.initState();
    final tx = widget.initialTx;
    _accountId = (tx != null && _validAccounts.contains(tx.accountId)) ? tx.accountId : 'pojok_bayar';
    _txType = (tx != null && _validTypes.contains(tx.txType)) ? tx.txType : 'pulsa';
    _titleCtrl = TextEditingController(text: tx?.title ?? '');

    if (tx == null) {
      _aCtrl = TextEditingController();
      _bCtrl = TextEditingController();
    } else if (tx.txType == 'tarik_tunai') {
      _aCtrl = TextEditingController(text: tx.accountDelta.abs().toString());
      _bCtrl = TextEditingController(text: tx.profit.toString());
    } else if (tx.txType == 'bunga_seabank') {
      _aCtrl = TextEditingController(text: tx.sellIn.toString());
      _bCtrl = TextEditingController();
    } else {
      _aCtrl = TextEditingController(text: tx.modalOut.toString());
      _bCtrl = TextEditingController(text: tx.sellIn.toString());
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _aCtrl.dispose();
    _bCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initialTx != null;
    final isWithdraw = _txType == 'tarik_tunai';

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            isEdit ? 'Edit Transaksi' : 'Input Transaksi Cepat',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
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
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(labelText: 'Keterangan (mis. Pulsa 5rb)'),
          ),
          TextField(
            controller: _aCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: isWithdraw ? 'Nominal Tarik Tunai (masuk saldo)' : 'Modal / Keluar (Rp)',
            ),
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
                final defaultDate =
                    '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                final title = _titleCtrl.text.trim().isEmpty ? 'Transaksi' : _titleCtrl.text.trim();

                if (isEdit) {
                  final existing = widget.initialTx!;
                  await widget.repo.updateTransaction(
                    id: existing.id!,
                    txDate: existing.txDate,
                    title: title,
                    accountId: _accountId,
                    txType: _txType,
                    modalOrWithdraw: a,
                    sellOrAdmin: b,
                    weekKey: existing.weekKey,
                  );
                } else {
                  await widget.repo.insertTransaction(
                    txDate: defaultDate,
                    title: title,
                    accountId: _accountId,
                    txType: _txType,
                    modalOrWithdraw: a,
                    sellOrAdmin: b,
                    weekKey: '2027-W01',
                  );
                }
                if (!context.mounted) return;
                Navigator.pop(context, true);
              },
              child: Text(isEdit ? 'Simpan Perubahan' : 'Simpan Transaksi'),
            ),
          ),
        ],
      ),
    );
  }
}
