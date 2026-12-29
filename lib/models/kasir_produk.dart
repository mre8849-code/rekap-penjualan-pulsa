class KasirProduk {
  final String id;
  final String operator;
  final String nama;
  final int modal;
  final int hargaJual;

  const KasirProduk({
    required this.id,
    required this.operator,
    required this.nama,
    required this.modal,
    required this.hargaJual,
  });

  int get laba => hargaJual - modal;
}

const List<KasirProduk> katalogAwal = [
  KasirProduk(
    id: 'axis-5',
    operator: 'AXIS',
    nama: '[AXIS] 5.000',
    modal: 6120,
    hargaJual: 8000,
  ),
  KasirProduk(
    id: 'pln-20',
    operator: 'Token PLN',
    nama: '[PLN] Token 20.000',
    modal: 20500,
    hargaJual: 22500,
  ),
  KasirProduk(
    id: 'tsel-10',
    operator: 'Telkomsel',
    nama: '[TSEL] 10.000',
    modal: 10800,
    hargaJual: 13000,
  ),
  KasirProduk(
    id: 'isat-10',
    operator: 'Indosat',
    nama: '[ISAT] 10.000',
    modal: 10500,
    hargaJual: 12500,
  ),
  KasirProduk(
    id: 'xl-10',
    operator: 'XL',
    nama: '[XL] 10.000',
    modal: 10700,
    hargaJual: 12800,
  ),
];
