class KasirProduk {
  final String operator;
  final String nama;
  final int modal;
  final int hargaJual;

  const KasirProduk({
    required this.operator,
    required this.nama,
    required this.modal,
    required this.hargaJual,
  });
}

const List<KasirProduk> daftarProdukKasir = [
  KasirProduk(operator: 'AXIS', nama: 'Pulsa 5.000', modal: 6120, hargaJual: 8000),
  KasirProduk(operator: 'AXIS', nama: 'Pulsa 10.000', modal: 11150, hargaJual: 13000),
  KasirProduk(operator: 'Telkomsel', nama: 'Pulsa 5.000', modal: 5850, hargaJual: 8000),
  KasirProduk(operator: 'Telkomsel', nama: 'Pulsa 10.000', modal: 10850, hargaJual: 13000),
  KasirProduk(operator: 'Indosat', nama: 'Pulsa 5.000', modal: 5900, hargaJual: 8000),
  KasirProduk(operator: 'XL', nama: 'Pulsa 5.000', modal: 5950, hargaJual: 8000),
  KasirProduk(operator: 'Smartfren', nama: 'Pulsa 5.000', modal: 5600, hargaJual: 7500),
  KasirProduk(operator: 'Token PLN', nama: 'Token 20.000', modal: 20250, hargaJual: 22500),
  KasirProduk(operator: 'Token PLN', nama: 'Token 50.000', modal: 50250, hargaJual: 52500),
];
