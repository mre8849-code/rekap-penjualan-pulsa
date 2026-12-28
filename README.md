# Rekap Pulsa & Kas (Flutter Pribadi)

Starter proyek Flutter siap *build* APK untuk pemakaian pribadi:
- SQLite lokal (`pulsa_cashflow.db`) dengan saldo awal **Pojok Bayar**, **AeMitra**, **BRImo**, **SeaBank** (`Rp 1.000.000` masing-masing) dan **Uang Laci** (`Rp 3.000.000`).
- Logika khusus **Tarik Tunai** (saldo jalur bertambah penuh, laci berkurang bersih `nominal - admin`, laba = admin).
- Sorotan mencolok pada **Total Uang Laci** dan cek rekonsiliasi aset (`KLOP (0)`).
- Kunci biometrik/PIN (`local_auth`) + ekspor backup JSON.

## Cara Build APK Tanpa Android Studio Berat
1. Buat repository baru di GitHub dan unggah isi folder ini.
2. Jalankan *workflow* **Build Android APK (Pribadi)** di tab *Actions*.
3. Unduh artefak `app-release.apk` lalu pasang di HP Android Anda.
