import 'package:flutter/material.dart';
import '../models/kasir_produk.dart';

enum ModeTransaksi {
  pulsaToken('Pulsa & Token'),
  nonPulsa('Non-Pulsa (Bebas)'),
  tarikTunai('Tarik Tunai'),
  pengeluaranLaci('Pengeluaran Laci');

  final String label;
  const ModeTransaksi(this.label);
}

class KasirTab extends StatefulWidget {
  final bool isCloudOk;
  final VoidCallback onSyncTap;
  final void Function(Map<String, dynamic> payload) onSimpanStruk;

  const KasirTab({
    super.key,
    required this.isCloudOk,
    required this.onSyncTap,
    required this.onSimpanStruk,
  });

  @override
  State<KasirTab> createState() => _KasirTabState();
}

class _KasirTabState extends State<KasirTab> {
  ModeTransaksi _mode = ModeTransaksi.pulsaToken;
  String _operatorDipilih = 'Semua';
  KasirProduk _produkDipilih = katalogAwal.first;

  String _akunServer = 'Pojok Bayar';
  String _pembayaran = 'Cash (Uang Laci)';
  DateTime _tanggal = DateTime.now();

  final _tujuanCtrl = TextEditingController();
  final _pembeliCtrl = TextEditingController();
  final _nominalBebasCtrl = TextEditingController();
  final _modalBebasCtrl = TextEditingController();

  final List<String> _operators = const [
    'Semua',
    'Token PLN',
    'Telkomsel',
    'Indosat',
    'XL',
    'AXIS',
  ];

  final List<String> _kanalServer = const [
    'Pojok Bayar',
    'AeMitra',
    'BRImo',
    'SeaBank',
  ];

  final List<String> _metodeBayar = const [
    'Cash (Uang Laci)',
    'QRIS',
    'Transfer',
  ];

  List<KasirProduk> get _produkTersaring {
    if (_operatorDipilih == 'Semua') return katalogAwal;
    final hasil = katalogAwal
        .where((p) => p.operator.toLowerCase() == _operatorDipilih.toLowerCase())
        .toList();
    return hasil.isEmpty ? katalogAwal : hasil;
  }

  String _formatRp(int angka) {
    final s = angka.abs().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]}.',
    );
    return angka < 0 ? '-Rp $s' : 'Rp $s';
  }

  String _formatTanggal(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  Future<void> _pilihTanggal() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _tanggal = picked);
    }
  }

  void _simpanDanBuatStruk() {
    final isCatalog = _mode == ModeTransaksi.pulsaToken;
    final modal = isCatalog
        ? _produkDipilih.modal
        : (int.tryParse(_modalBebasCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0);
    final hargaJual = isCatalog
        ? _produkDipilih.hargaJual
        : (int.tryParse(_nominalBebasCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0);

    final payload = <String, dynamic>{
      'mode': _mode.label,
      'produk': isCatalog ? _produkDipilih.nama : _mode.label,
      'modal': modal,
      'harga_jual': hargaJual,
      'laba': _mode == ModeTransaksi.pengeluaranLaci ? -hargaJual : (hargaJual - modal),
      'akun_server': _akunServer,
      'pembayaran': _pembayaran,
      'tanggal': _tanggal.toIso8601String(),
      'tujuan': _tujuanCtrl.text.trim(),
      'keterangan': _pembeliCtrl.text.trim(),
      'sync_status': widget.isCloudOk ? 'synced' : 'pending_offline',
    };

    widget.onSimpanStruk(payload);
  }

  @override
  void dispose() {
    _tujuanCtrl.dispose();
    _pembeliCtrl.dispose();
    _nominalBebasCtrl.dispose();
    _modalBebasCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listProduk = _produkTersaring;
    if (!listProduk.contains(_produkDipilih)) {
      _produkDipilih = listProduk.first;
    }

    final isCatalog = _mode == ModeTransaksi.pulsaToken;
    final modal = isCatalog
        ? _produkDipilih.modal
        : (int.tryParse(_modalBebasCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0);
    final jual = isCatalog
        ? _produkDipilih.hargaJual
        : (int.tryParse(_nominalBebasCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0);
    final laba = _mode == ModeTransaksi.pengeluaranLaci ? -jual : (jual - modal);

    return Column(
      children: [
        Container(
          color: const Color(0xFF16324F),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'REKAP PENJUALAN PULSA',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      _formatTanggal(_tanggal),
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: widget.onSyncTap,
                icon: const Icon(Icons.sync, color: Colors.white),
                tooltip: 'Sync',
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: widget.isCloudOk ? const Color(0xFF1F8A5B) : const Color(0xFFB45309),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  widget.isCloudOk ? 'Cloud OK' : 'Offline',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.7,
                children: ModeTransaksi.values.map((m) {
                  final active = m == _mode;
                  final isDanger = m == ModeTransaksi.pengeluaranLaci;
                  return ChoiceChip(
                    label: Center(
                      child: Text(
                        m.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: active
                              ? Colors.white
                              : (isDanger ? const Color(0xFFDC2626) : const Color(0xFF1E293B)),
                        ),
                      ),
                    ),
                    selected: active,
                    selectedColor: isDanger ? const Color(0xFFDC2626) : const Color(0xFF16324F),
                    onSelected: (_) => setState(() => _mode = m),
                  );
                }).toList(),
              ),
              if (isCatalog) ...[
                const SizedBox(height: 14),
                const Text('Pilih Operator', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _operators.map((op) {
                      final selected = op == _operatorDipilih;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(op),
                          selected: selected,
                          selectedColor: const Color(0xFF16324F),
                          labelStyle: TextStyle(color: selected ? Colors.white : Colors.black87),
                          onSelected: (_) => setState(() => _operatorDipilih = op),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Pilih Nominal Pulsa / Token PLN', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                DropdownButtonFormField<KasirProduk>(
                  initialValue: _produkDipilih,
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                  items: listProduk
                      .map((p) => DropdownMenuItem(
                            value: p,
                            child: Text('${p.nama} — ${_formatRp(p.hargaJual)}'),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _produkDipilih = v);
                  },
                ),
              ] else ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _modalBebasCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Modal', border: OutlineInputBorder()),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _nominalBebasCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Harga / Nominal', border: OutlineInputBorder()),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _metricBox('Modal', _formatRp(modal), const Color(0xFFF8FAFC), const Color(0xFF0F172A))),
                  const SizedBox(width: 8),
                  Expanded(child: _metricBox('Harga Jual', _formatRp(jual), const Color(0xFFF8FAFC), const Color(0xFF0F172A))),
                  const SizedBox(width: 8),
                  Expanded(child: _metricBox('Laba', _formatRp(laba), const Color(0xFFECFDF5), const Color(0xFF15803D))),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _akunServer,
                      decoration: const InputDecoration(labelText: 'Akun Server / Modal', border: OutlineInputBorder()),
                      items: _kanalServer.map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
                      onChanged: (v) => setState(() => _akunServer = v ?? _akunServer),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _pembayaran,
                      decoration: const InputDecoration(labelText: 'Pembayaran Pelanggan', border: OutlineInputBorder()),
                      items: _metodeBayar.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                      onChanged: (v) => setState(() => _pembayaran = v ?? _pembayaran),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                readOnly: true,
                controller: TextEditingController(text: _formatTanggal(_tanggal)),
                decoration: InputDecoration(
                  labelText: 'Tanggal Transaksi',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(onPressed: _pilihTanggal, icon: const Icon(Icons.calendar_today)),
                ),
                onTap: _pilihTanggal,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tujuanCtrl,
                      decoration: const InputDecoration(
                        labelText: 'No. HP / ID Pelanggan (Opsional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _pembeliCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Pembeli / Ket. (Opsional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1F8A5B)),
                  onPressed: _simpanDanBuatStruk,
                  child: const Text('SIMPAN & BUAT STRUK', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metricBox(String label, String value, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: fg)),
        ],
      ),
    );
  }
}
