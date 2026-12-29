import 'package:flutter/material.dart';
import '../models/kasir_produk.dart';

class KasirTab extends StatefulWidget {
  final bool isCloudOk;
  final VoidCallback onSyncTap;
  final Future<void> Function(Map<String, dynamic> payload) onSimpanStruk;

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
  static const List<String> _modes = [
    'Pulsa & Token',
    'Non-Pulsa (Bebas)',
    'Tarik Tunai',
    'Pengeluaran Laci',
  ];

  static const List<String> _operators = [
    'Semua',
    'Token PLN',
    'Telkomsel',
    'Indosat',
    'XL',
    'AXIS',
    'Smartfren',
  ];

  static const List<String> _kanals = [
    'Pojok Bayar',
    'AeMitra',
    'BRImo',
    'SeaBank',
    'myBCA',
    'Cash (Uang Laci)',
  ];

  static const List<String> _pembayaran = [
    'Cash (Uang Laci)',
    'QRIS',
    'Transfer Bank',
  ];

  String _mode = _modes.first;
  String _operator = _operators.first;
  late KasirProduk _produkDipilih;
  String _kanal = _kanals.first;
  String _bayar = _pembayaran.first;
  DateTime _tanggal = DateTime.now();

  final TextEditingController _tujuanCtrl = TextEditingController();
  final TextEditingController _pembeliCtrl = TextEditingController();
  final TextEditingController _modalBebasCtrl = TextEditingController();
  final TextEditingController _jualBebasCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _produkDipilih = daftarProdukKasir.first;
  }

  @override
  void dispose() {
    _tujuanCtrl.dispose();
    _pembeliCtrl.dispose();
    _modalBebasCtrl.dispose();
    _jualBebasCtrl.dispose();
    super.dispose();
  }

  List<KasirProduk> get _produkTersaring {
    if (_operator == 'Semua') return daftarProdukKasir;
    final hasil =
        daftarProdukKasir.where((p) => p.operator == _operator).toList();
    return hasil.isEmpty ? daftarProdukKasir : hasil;
  }

  int _parseRupiah(String text) {
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  String _formatRp(int angka) {
    final s = angka.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return 'Rp ${buf.toString()}';
  }

  String _formatTanggal(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  int get _modal {
    if (_mode == 'Pulsa & Token') return _produkDipilih.modal;
    return _parseRupiah(_modalBebasCtrl.text);
  }

  int get _hargaJual {
    if (_mode == 'Pulsa & Token') return _produkDipilih.hargaJual;
    if (_mode == 'Pengeluaran Laci') return 0;
    return _parseRupiah(_jualBebasCtrl.text);
  }

  int get _laba {
    if (_mode == 'Pengeluaran Laci') return -_modal;
    return _hargaJual - _modal;
  }

  Future<void> _pilihTanggal() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2023),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _tanggal = picked);
    }
  }

  Future<void> _simpanDanBuatStruk() async {
    final namaProduk = _mode == 'Pulsa & Token'
        ? '[${_produkDipilih.operator}] ${_produkDipilih.nama}'
        : _mode;

    final payload = <String, dynamic>{
      'mode': _mode,
      'operator': _mode == 'Pulsa & Token' ? _produkDipilih.operator : _mode,
      'produk': namaProduk,
      'modal': _modal,
      'harga_jual': _hargaJual,
      'laba': _laba,
      'akun_server': _kanal,
      'pembayaran': _bayar,
      'tanggal': _tanggal.toIso8601String().split('T').first,
      'sync_status': widget.isCloudOk ? 'SYNCED' : 'PENDING',
    };

    await widget.onSimpanStruk(payload);
    _tujuanCtrl.clear();
    _pembeliCtrl.clear();
    _modalBebasCtrl.clear();
    _jualBebasCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF16324F);
    final listProduk = _produkTersaring;
    if (!listProduk.contains(_produkDipilih)) {
      _produkDipilih = listProduk.first;
    }

    return Column(
      children: [
        Container(
          color: navy,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'REKAP PENJUALAN PULSA',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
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
                tooltip: 'Sinkronkan',
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: widget.isCloudOk
                      ? const Color(0xFF1F8A5B)
                      : const Color(0xFFC27803),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  widget.isCloudOk ? 'Cloud OK' : 'Pending',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _modes.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 3.25,
                ),
                itemBuilder: (_, i) {
                  final m = _modes[i];
                  final aktif = _mode == m;
                  final isExpense = m == 'Pengeluaran Laci';
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _mode = m),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: aktif ? navy : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: aktif ? navy : Colors.black26,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (aktif) ...[
                            const Icon(
                              Icons.check_circle,
                              color: Colors.white,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              m,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: aktif
                                    ? Colors.white
                                    : (isExpense
                                        ? const Color(0xFFD63031)
                                        : Colors.black87),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (_mode == 'Pulsa & Token') ...[
                const SizedBox(height: 12),
                const Text(
                  'Pilih Operator',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _operators.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) {
                      final op = _operators[i];
                      final selected = _operator == op;
                      return ChoiceChip(
                        label: Text(op, style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: navy,
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => setState(() => _operator = op),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Pilih Nominal Pulsa / Token PLN',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<KasirProduk>(
                  value: _produkDipilih,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: listProduk
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text(
                            '[${p.operator}] ${p.nama} — ${_formatRp(p.hargaJual)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _produkDipilih = val);
                  },
                ),
              ] else ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _modalBebasCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: _mode == 'Pengeluaran Laci'
                              ? 'Nominal Keluar'
                              : 'Modal',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    if (_mode != 'Pengeluaran Laci') ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _jualBebasCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Harga Jual',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _metricBox(
                      'Modal',
                      _formatRp(_modal),
                      const Color(0xFFF3F5F8),
                      Colors.black87,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _metricBox(
                      'Harga Jual',
                      _formatRp(_hargaJual),
                      const Color(0xFFF3F5F8),
                      Colors.black87,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _metricBox(
                      'Laba',
                      _formatRp(_laba),
                      const Color(0xFFE7F6EE),
                      const Color(0xFF1F8A5B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _kanal,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Kanal Server',
                        labelStyle: TextStyle(fontSize: 12),
                        border: OutlineInputBorder(),
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      items: _kanals
                          .map(
                            (k) => DropdownMenuItem(
                              value: k,
                              child: Text(
                                k,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _kanal = v ?? _kanal),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _bayar,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pembayaran',
                        labelStyle: TextStyle(fontSize: 12),
                        border: OutlineInputBorder(),
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      items: _pembayaran
                          .map(
                            (b) => DropdownMenuItem(
                              value: b,
                              child: Text(
                                b,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _bayar = v ?? _bayar),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: _pilihTanggal,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Tanggal Transaksi',
                    labelStyle: TextStyle(fontSize: 12),
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    suffixIcon: Icon(Icons.calendar_today, size: 18),
                  ),
                  child: Text(
                    _formatTanggal(_tanggal),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tujuanCtrl,
                      decoration: const InputDecoration(
                        labelText: 'No. HP / ID Pelanggan',
                        labelStyle: TextStyle(fontSize: 12),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _pembeliCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Pembeli',
                        labelStyle: TextStyle(fontSize: 12),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F8A5B),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _simpanDanBuatStruk,
                  child: const Text(
                    'SIMPAN & BUAT STRUK',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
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
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
