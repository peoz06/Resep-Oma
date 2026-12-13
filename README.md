# Resep Oma

**Resep Oma** adalah aplikasi Android komunitas resep masakan Indonesia. Pengguna
bisa mengunggah resep keluarga, menyimpan favorit, memberi ulasan dan rating,
mengikuti koki lain, dan menerima notifikasi aktivitas — semuanya dalam satu
aplikasi ringan dengan mode gelap dan mode tamu.

Dibangun dengan Flutter. Login memakai Firebase Auth, data resep dan profil
disimpan di Firestore, sedangkan foto (avatar dan foto resep) disimpan di
Supabase Storage.

## Kelebihan

- **Resep komunitas, bukan resep pabrik.** Siapa pun bisa mengunggah resep
  lengkap dengan foto, bahan, dan langkah memasak.
- **Koleksi Spesial dan pencarian.** Resep dikelompokkan ke kategori, bisa
  dicari, dan difilter sesuai selera.
- **Favorit yang tersinkron.** Simpan resep favorit; daftarnya ikut diperbarui
  saat kamu membuka aplikasi di perangkat lain.
- **Suka, recook, dan ulasan.** Beri tanda suka, bagikan hasil recook, dan
  tulis ulasan bintang 1–5.
- **Ikuti koki favorit.** Pantau resep baru dari akun yang kamu ikuti.
- **Notifikasi aktivitas.** Ketahui saat resepmu disukai, di-recook, atau diulas.
- **Bagikan resep.** Kirim resep beserta tautannya lewat WhatsApp dan aplikasi
  lain dengan satu tombol.
- **Mode tamu.** Baca resep tanpa membuat akun; daftar hanya saat ingin
  menyimpan atau mengunggah.
- **Mode gelap.** Nyaman dibaca malam hari, pilihan tema diingat per perangkat.
- **Moderasi komunitas.** Ada laporan konten, verifikasi resep, dan panel admin
  agar isi tetap layak.
- **Gratis dan terbuka.** Tidak ada iklan, tidak ada langganan, dan kodenya
  terbuka untuk siapa saja.

## Panduan instalasi di ponsel

Aplikasi ini dipasang langsung dari file **APK**, tidak lewat Play Store.
Cukup ponsel Android 7.0 ke atas.

1. **Unduh file APK** yang dibagikan pengurus komunitas (namanya
   `app-release.apk`, ukurannya sekitar 59 MB). Simpan di folder Unduhan.
2. **Buka file APK** dari aplikasi File/Unduhan. Ketuk filenya.
3. Kalau muncul peringatan **"Demi keamanan, ponsel ini diblokir…"**, ketuk
   **Setelan** → aktifkan **Izinkan dari sumber ini** (atau "Instal aplikasi
   tidak dikenal") untuk aplikasi File/Chrome yang kamu pakai. Kembali, lalu
   ketuk **Instal**.
4. Kalau muncul **"Play Protect tidak mengenali aplikasi ini"**, pilih
   **Instal tetap** (atau "Tetap instal"). Ini normal untuk aplikasi di luar
   Play Store.
5. Tunggu sampai selesai, lalu ketuk **Buka**. Ikon **Resep Oma** akan muncul
   di layar utama.
6. **Sudah pernah memasang versi lama?** Jika muncul
   "Aplikasi tidak terpasang", hapus dulu aplikasi Resep Oma versi lama, baru
   pasang APK baru.

Tips:

- Unduh APK hanya dari pengurus komunitas. Jangan dari sumber tidak dikenal.
- Login Google memerlukan aplikasi Google/Play Services yang aktif di ponsel.
- Aplikasi butuh internet untuk memuat resep dan mengunggah foto.

## Ingin berkontribusi?

Project ini **terbuka untuk umum** dengan lisensi [MIT](LICENSE). Silakan fork,
pelajari, dan kembangkan sesuai kebutuhan komunitasmu.

1. **Fork** repo ini lewat tombol *Fork* di GitHub.
2. **Clone** hasil fork-mu, lalu buat branch baru untuk perubahanmu.
3. Jalankan `flutter pub get`, lalu `flutter analyze` dan `flutter test` sebelum
   mengirim perubahan.
4. Kirim **Pull Request** dengan penjelasan singkat: masalah apa yang
   diselesaikan dan bagaimana cara mengujinya.

Yang sangat membantu:

- Laporan bug dengan langkah reproduksi yang jelas.
- Perbaikan teks, tata letak, dan aksesibilitas.
- Resep contoh dan dokumentasi.
- Fitur baru yang dibahas dulu lewat Issue agar tidak tumpang tindih.

Jangan pernah meng-commit kunci rahasia: `android/key.properties`, keystore
`.jks`, `supabase.local.json`, atau kredensial server. Semua itu sudah
di-ignore Git — pertahankan begitu.

## Untuk pengembang

Konfigurasi lokal dan build rilis:

```bash
flutter pub get
cp supabase.example.json supabase.local.json   # isi URL + publishable key project
flutter run --dart-define-from-file=supabase.local.json
```

Build APK rilis (butuh `android/key.properties` dan keystore tim; build release
menolak berjalan tanpa keduanya):

```bash
flutter build apk --release --dart-define-from-file=supabase.local.json
```

Keystore tim: alias `resepoma`, SHA-1
`3E:4A:8D:01:FC:09:D1:85:50:59:10:3F:CE:E7:C4:7D:AD:91:B8:F9` (sudah terdaftar
di `android/app/google-services.json`). Minta file dan password lewat kanal
privat. SHA-1 APK hasil build harus sama, kalau tidak Google Sign-In gagal
dengan `ApiException: 10`.

Panduan lebih dalam:

- [Konfigurasi bucket, upload, dan batas Supabase](SUPABASE_STORAGE.md)
- [Moderasi, aturan akses, dan tes Firestore](MODERASI_FIREBASE.md)
- [Konfigurasi Firebase per platform](FIREBASE_MIGRATION_GUIDE.md)

Lisensi: [MIT](LICENSE).

Catatan rilis: `applicationId` saat ini `com.example.dapurkita`, cocok untuk
distribusi APK langsung tetapi **tidak diterima Play Store**. Link Play Store di
fitur bagikan (`lib/widgets/recipe_detail_sheet.dart`) baru berfungsi setelah
aplikasi terdaftar di Play Store. Ganti `applicationId` hanya sebelum rilis
publik pertama — setelah dipublikasikan, nilainya tidak bisa diubah.
