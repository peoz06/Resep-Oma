What this repo does: **Resep Oma adalah aplikasi Flutter komunitas resep**, dengan Firebase Auth, Firestore, dan penyimpanan foto Supabase. Folder `src/` berisi prototipe React terpisah, bukan aplikasi produksi. **Asumsi beban:** komunitas kecil–menengah, ribuan resep, puluhan pengguna aktif bersamaan, dan sebagian akun memakai beberapa perangkat.

# Audit Resep Oma — 25 November 2026

**Kesimpulan: fitur inti cukup untuk pilot terbatas. Fokus perbaikan adalah perilaku aplikasi, bukan setup database.**

## Cakupan dan klarifikasi pemilik proyek

- Audit mencakup working tree pada saat sesi audit, termasuk perubahan lokal yang sudah ada.
- Tidak ada kode aplikasi yang diubah selama audit.
- Pemilik proyek mengonfirmasi bahwa konfigurasi dan aturan keamanan Firebase/Supabase sudah diterapkan. Tim menggunakan proyek cloud bersama yang sama.
- Karena itu, kesiapan konfigurasi dan deploy rules **bukan penghambat** dalam penilaian akhir ini.
- Rules live tidak dibaca atau dinilai ulang. Rules lokal tidak dianggap pasti sama dengan rules live.
- Temuan awal tentang akses favorit oleh akun diblokir tidak dilanjutkan sebagai prioritas, sesuai cakupan yang diminta pemilik.
- Berkas migrasi SQL yang belum dilacak Git diturunkan menjadi kebutuhan dokumentasi/pemulihan konfigurasi, bukan masalah kesiapan database live.
- Fitur bergantung cloud dinilai **siap diuji**, bukan menunggu konfigurasi. Keberhasilan alur langsung tetap belum dibuktikan oleh audit statis.

## Peta proyek dan dasar audit

- **Aplikasi utama:** `lib/main.dart`, lalu `lib/screens/main_navigation_screen.dart`.
- **Login dan profil:** `lib/services/auth_service.dart`.
- **Resep, aktivitas, dan admin:** `lib/services/recipe_service.dart`.
- **Foto:** `lib/services/storage_service.dart` dan `lib/services/supabase_service.dart`.
- **Aturan database lokal:** `firestore.rules`. Aturan penyimpanan foto memakai policy SQL Supabase, terpisah dari Firestore.
- **Build:** Flutter melalui `pubspec.yaml`; prototipe React melalui `package.json` dan Vite. Rilis Android sudah memiliki pemeriksaan keystore.
- **Tes tersedia:** 43 deklarasi tes Flutter, 39 tes rules Firestore, dan satu skrip pemeriksaan SQL Supabase. Angka ini hasil pembacaan, **bukan hasil menjalankan tes**.
- Tidak ditemukan alur pembayaran atau pekerja latar belakang milik aplikasi. Penulisan aktivitas berjalan dari klien.

MCP dipakai untuk memetakan arsitektur, simbol, hubungan pemanggilan, dan cakupan indeks. Indeks bertanggal **25 November 2026**. Beberapa badan fungsi Dart tidak terbaca lengkap oleh graph; temuan diperiksa langsung pada sumber.

### Alur utama

- **Masuk akun:** form login/registrasi memanggil Firebase Auth, memuat profil Firestore, lalu membuka navigasi sesuai role dan status akun.
- **Membaca resep:** navigasi memuat katalog Firestore per halaman, kemudian menambahkan status favorit, suka, dan kepemilikan akun.
- **Menerbitkan resep:** form memeriksa isian, mengunggah foto lokal ke Supabase, lalu menyimpan URL dan isi resep ke Firestore. Kedua layanan tidak berbagi transaksi.
- **Aktivitas sosial:** suka dan recook memperbarui aktivitas serta penghitung resep dalam transaksi. Ulasan dapat membuat notifikasi melalui batch.
- **Admin:** panel memanggil service untuk verifikasi/hapus resep, penanganan laporan, serta perubahan role dan status pengguna.
- **Prototipe React:** interaksi memakai data contoh dan state lokal, bukan layanan aplikasi Flutter.

## Fitur yang sudah fungsional

**“Fungsional” berarti alur tersedia di kode, bukan bukti keberhasilan pada perangkat atau layanan nyata. Konfigurasi cloud dianggap sudah selesai sesuai konfirmasi pemilik.**

| Fitur | Penilaian |
|---|---|
| Mode tamu, beranda, katalog dan detail resep | Layak uji coba. Resep publik dapat dibaca tanpa login. |
| Registrasi, login email, logout, pemulihan sandi | Alur tersedia melalui Firebase Auth. Login nyata belum dibuktikan dalam audit ini. |
| Google Sign-In Android/web | Implementasi tersedia dan siap diuji dengan konfigurasi proyek bersama. |
| Edit nama, email, avatar, kata sandi | Tersedia. Perubahan email menunggu konfirmasi; perubahan kata sandi meminta autentikasi ulang. |
| Buat, edit, hapus resep sendiri | Tersedia, termasuk bahan, langkah, foto utama, dan dua foto tambahan. |
| Favorit | Tersimpan per akun dan memakai transaksi. Sinkronisasi antarperangkat masih kurang. |
| Suka dan recook | Tersimpan, penghitung memakai transaksi; recook dibatasi sekali per akun per resep. |
| Ulasan dan rating | Tersedia: satu ulasan per akun per resep, bisa diperbarui atau dihapus pemilik. |
| Mengikuti koki | Follow/unfollow dan jumlah pengikut tersedia. |
| Laporan komunitas | Pengguna dapat melapor; admin dapat membaca dan menyelesaikan laporan. |
| Pengelolaan admin | Verifikasi/hapus resep, ubah role, tangguhkan, blokir, dan aktifkan pengguna tersedia. |
| Draf teks | Simpan, pulihkan, dan hapus tersedia. Ada kelemahan penghapusan antarperangkat. |
| Pencocokan bahan kulkas | Berfungsi sebagai pencarian kata pada resep yang sudah dimuat, **bukan AI**. |
| Notifikasi dalam aplikasi | Aktivitas suka, recook, dan ulasan tersedia; dapat ditandai dibaca. |

Dasar utama: `lib/services/auth_service.dart:93-373`, `lib/services/recipe_service.dart:160-828`, dan layar pemanggilnya.

## Fitur yang belum ada atau belum lengkap

| Fitur | Kondisi sekarang |
|---|---|
| Pencarian dan peringkat seluruh katalog | Hanya memakai resep yang sudah dimuat. Pengguna harus memuat halaman berikutnya. |
| Riwayat ulasan/notifikasi lengkap | Maksimal 20 ulasan dan 30 notifikasi terbaru. Ini batas yang sudah dinyatakan. |
| Rating seluruh ulasan | Rata-rata hanya dari maksimal 20 ulasan terbaru. |
| Pengelolaan akun oleh admin | “Tambah Pengguna” hanya membuat catatan pending, bukan akun login atau undangan email. |
| Moderasi ulasan oleh admin | Rules lokal mengizinkan penghapusan, tetapi tombol antarmuka hanya muncul untuk penulis ulasan. |
| Edit resep orang lain oleh admin | Dukungan service ada, tetapi alur antarmuka belum tersedia. |
| Penghapusan akun dan seluruh datanya | Belum tersedia. |
| Pembersihan foto lama/gagal simpan | Belum otomatis. Foto tetap tersimpan setelah penggantian atau penghapusan resep. |
| Kuota upload per akun | Belum tersedia dalam implementasi repo. Status moderasi Firestore tidak otomatis mengubah akses Supabase. |
| Verifikasi email wajib | Pengiriman tautan tersedia, tetapi akun belum terverifikasi tetap bisa dipakai. |
| Berbagi tautan langsung resep | Baru menyalin ringkasan ke clipboard; belum ada tautan yang langsung membuka resep. |
| Notifikasi saat aplikasi ditutup | Belum ada push notification. |
| Daftar koki yang diikuti/feed khusus | Baru hubungan follow dan penghitungnya. |
| Login Apple, pencarian suara, Gemini | Belum terimplementasi. Tombol mikrofon hanya menampilkan pesan. |
| Mode gelap | Sakelar berfungsi, tetapi beberapa warna salah dan pilihan hilang setelah aplikasi dibuka ulang. |
| Dukungan lintas platform | iOS/macOS masih kurang konfigurasi aplikasi; Google Windows bermasalah; Firebase Linux belum didukung konfigurasi proyek. |
| Prototipe React | Login, admin, unggah, dan perubahan profil berupa simulasi/state lokal. Tidak layak untuk data pengguna nyata. |

Batas bertanda `shortcut:`—misalnya satu draf, 12 bahan/langkah, serta batas riwayat—**tidak dihitung sebagai cacat tersendiri**.

## Must fix — wajib sebelum rilis publik

1. **Resep yang sudah berubah tetap mendapat verifikasi admin — `lib/services/recipe_service.dart:250-285`, `firestore.rules:144-160`**
   - **Apa ini:** Admin menandai resep sebagai terverifikasi.
   - **Masalah:** Setelah disetujui, pemilik dapat mengganti bahan, langkah, atau foto tanpa kehilangan tanda verifikasi dalam alur aplikasi saat ini.
   - **Perbaikan:** Reset `verified` menjadi `false` saat isi resep berubah. Pastikan aturan yang sudah diterapkan mendukung pencabutan ini tanpa membolehkan pemilik memberikan verifikasi.
   - **Jika dibiarkan:** Isi yang belum diperiksa tetap tampil sebagai resep terverifikasi. Ini masalah perilaku verifikasi, bukan kesiapan deploy rules.

2. **Hapus draf dari Profil bisa menghapus versi baru — `lib/screens/profil_screen.dart:448-474`, `lib/services/recipe_service.dart:378-397`**
   - **Apa ini:** Profil menyediakan konfirmasi penghapusan draf.
   - **Masalah:** Perangkat A membuka konfirmasi untuk draf lama. Perangkat B menyimpan versi baru. Konfirmasi A menghapus versi B karena tidak mengirim `expectedVersion`.
   - **Perbaikan:** Kirim `RecipeService.draftVersion(snap.data!)` ke pelindung revisi yang sudah tersedia.
   - **Jika dibiarkan:** Tulisan terbaru pengguna bisa hilang meskipun service sudah menyediakan perlindungan.

## Should fix — perlu diperbaiki

3. **Favorit dari perangkat lain tidak dimuat ulang — `lib/screens/main_navigation_screen.dart:194-202,271-287`**
   - **Apa ini:** Daftar favorit dibentuk dari `_favoriteDates`.
   - **Masalah:** Setelah perangkat B menambah favorit, membuka tab Favorit di A tetap memakai daftar ID lama.
   - **Perbaikan:** Baca ulang tanggal/ID favorit saat memuat tab, lalu ambil resepnya. Tidak perlu listener baru.
   - **Jika dibiarkan:** Pengguna melihat daftar berbeda antarperangkat sampai sesi atau katalog dimuat ulang.

4. **Konfigurasi iOS belum cukup untuk foto dan Google — `ios/Runner/Info.plist:5-69`, `lib/services/auth_service.dart:260-265`**
   - **Apa ini:** Aplikasi menawarkan kamera, galeri, dan login Google.
   - **Masalah:** Plist belum memiliki deskripsi izin kamera/foto maupun konfigurasi callback Google. Membuka kamera dapat membuat iOS menghentikan aplikasi.
   - **Perbaikan:** Lengkapi izin dan konfigurasi Google pada aplikasi sebelum merilis iOS, lalu uji pada perangkat.
   - **Jika dibiarkan:** Build yang berhasil belum berarti fitur tersebut bisa dipakai. Konfigurasi cloud bersama tidak menggantikan konfigurasi native ini.

5. **Sandbox macOS belum mengizinkan koneksi keluar — `macos/Runner/DebugProfile.entitlements:5-10`, `macos/Runner/Release.entitlements:5-6`**
   - **Apa ini:** Aplikasi macOS berjalan dalam sandbox.
   - **Masalah:** `com.apple.security.network.client` tidak tersedia. Aplikasi membutuhkan koneksi keluar untuk cloud dan gambar.
   - **Perbaikan:** Tambahkan entitlement koneksi keluar pada konfigurasi debug/profile dan release.
   - **Jika dibiarkan:** Fitur jaringan macOS dapat gagal meskipun konfigurasi Firebase benar.

6. **Panduan Google Windows tidak cocok dengan redirect kode — `lib/services/google_auth_desktop.dart:41-65,138-145`, `FIREBASE_MIGRATION_GUIDE.md:103-114`**
   - **Apa ini:** Login memakai OAuth client Web dan callback localhost dengan port acak.
   - **Masalah:** Panduan hanya mendaftarkan `http://127.0.0.1`, sementara kode mengirim port dan `/callback`. Redirect client Web harus cocok dengan URI terdaftar.
   - **Perbaikan:** Untuk rilis minimum, nonaktifkan Google Windows dan gunakan email. Jika diperlukan, gunakan alur OAuth desktop yang didukung Google.
   - **Jika dibiarkan:** Mengikuti panduan repo masih dapat menghasilkan `redirect_uri_mismatch`. Pengaturan aktual Google Console belum diperiksa.

7. **Callback desktop memasukkan input mentah ke HTML — `lib/services/google_auth_desktop.dart:91-106,268-288`**
   - **Apa ini:** Halaman hasil login menampilkan parameter `error`.
   - **Masalah:** Permintaan lokal dengan `error=<img ... onerror=...>` masuk ke HTML tanpa escape. Pihak yang mengetahui port callback dapat menyisipkan skrip.
   - **Perbaikan:** Escape `message` memakai `HtmlEscape` dari `dart:convert` yang sudah diimpor.
   - **Jika dibiarkan:** Halaman lokal login dapat menjalankan HTML/JavaScript yang tidak dipercaya. Ini bukan bukti bypass Firebase Auth dan bukan masalah rules database.

8. **Daftar pribadi belum dibatasi seperti katalog — `lib/services/recipe_service.dart:208-224,409-415,445-448`, `lib/screens/favorit_screen.dart:232-234`**
   - **Apa ini:** Resep sendiri, metadata favorit, dan ID suka diambil seluruhnya.
   - **Masalah:** Akun dengan 2.000 favorit membutuhkan sekitar 67 query resep berurutan, ditambah pembacaan favorit. Layar juga membuat seluruh kartu sekaligus.
   - **Perbaikan:** Tambahkan halaman pada daftar pribadi dan bangun kartu secara bertahap, mengikuti pola katalog yang sudah ada.
   - **Jika dibiarkan:** Biaya baca, waktu tunggu, dan penggunaan memori tumbuh mengikuti seluruh riwayat akun.

9. **Tes rules belum menguji transaksi sosial milik service Flutter — `test/firestore/rules.test.mjs:309-378`, `test/audit_fixes_test.dart:378-421`**
   - **Apa ini:** Tes keamanan membuat batch sendiri; tes pembaruan tampilan memanggil callback secara manual.
   - **Masalah:** Jika `RecipeService.toggleLike()` lupa menulis notifikasi atau salah memperbarui penghitung, tes tersebut belum tentu gagal.
   - **Perbaikan:** Gunakan mock transport yang sudah ada untuk menguji service sebenarnya, termasuk penolakan dan dua operasi bersamaan.
   - **Jika dibiarkan:** Rules dapat benar sementara tombol aplikasi gagal menjalankan transaksi yang diwajibkan.

10. **Mode gelap mencampur teks terang dan kartu putih — `lib/theme/app_theme.dart:178-191`, `lib/widgets/recipe_detail_sheet.dart:473-497`**
    - **Apa ini:** Tema gelap mengubah warna judul menjadi terang.
    - **Masalah:** Kartu bahan tetap memakai warna putih tetap. Judul “Bahan-Bahan” memakai warna terang dari tema gelap.
    - **Perbaikan:** Gunakan pasangan warna permukaan/teks dari tema pada kartu tersebut dan bagian serupa.
    - **Jika dibiarkan:** Sebagian informasi sulit dibaca saat mode gelap aktif.

## Nice to have — perapian kecil

11. **Migrasi keamanan Supabase belum ikut Git — `.gitignore:15-16`, `SUPABASE_STORAGE.md:40-48`**
    - **Apa ini:** Dokumentasi merujuk dua berkas SQL untuk konfigurasi upload dan pengujiannya.
    - **Masalah:** Pada working tree saat audit, keduanya diabaikan Git dan belum dilacak. Clone baru tidak mendapat berkas tersebut.
    - **Perbaikan:** Jika konfigurasi perlu dapat dipulihkan dari repo, masukkan migrasi dan tes SQL ke Git. Tetap abaikan konfigurasi lokal.
    - **Jika dibiarkan:** Pemulihan atau pembuatan proyek pengganti bergantung pada konfigurasi di luar repo. **Bukan penghambat penggunaan proyek cloud bersama yang sudah dikonfigurasi.**

12. **Data pengguna contoh dan konfigurasi kosong tidak digunakan — `lib/models/recipe_model.dart:916-979`, `.env.example:1-9`**
    - **Apa ini:** Ada pembuat daftar admin contoh serta variabel Gemini dan `APP_URL`.
    - **Masalah:** Pencarian seluruh sumber, tes, konfigurasi, dan referensi string hanya menemukan deklarasinya. Variabel contoh juga memberi kesan integrasi tersebut tersedia.
    - **Perbaikan:** Hapus fungsi dan konfigurasi contoh yang tidak dipakai. Pertahankan contoh resep yang masih digunakan.
    - **Jika dibiarkan:** Tambahan kode dan petunjuk palsu tetap harus dipahami pengembang berikutnya.

13. **Dokumen status fitur sudah tertinggal — `panduan.md:27-37`**
    - **Apa ini:** Panduan merangkum kesiapan fitur.
    - **Masalah:** Dokumen menyebut pengguna/laporan diambil tanpa batas halaman, padahal service sekarang memakai 25 dokumen per halaman.
    - **Perbaikan:** Koreksi bagian tersebut dan jadikan README rujukan batas terbaru.
    - **Jika dibiarkan:** Tim dapat merencanakan perbaikan untuk masalah yang sudah selesai.

## Prioritas tindak lanjut

- Dahulukan pencabutan verifikasi setelah edit dan perlindungan penghapusan draf antarperangkat.
- Perbaiki pemuatan ulang favorit dan tes transaksi sosial melalui service Flutter.
- Untuk platform selain Android, selesaikan konfigurasi native dan alur login sebelum menyatakan dukungan rilis.
- Uji login, upload, dan moderasi langsung pada proyek bersama. Tidak perlu mengulang setup database yang sudah dikonfirmasi selesai.

**Verdict:** Cocok untuk pilot terbatas. Konfigurasi database dianggap selesai; kesiapan produksi penuh masih bergantung pada perbaikan perilaku aplikasi dan pengujian langsung.

**Lean: -73 lines, -0 dependencies possible.** Tidak menghitung dependency yang sudah dihapus dalam perubahan lokal pengguna.

**Not checked:** Tes/build tidak dijalankan; login/upload nyata, rules produksi, data cloud lama, performa perangkat, backup, dan pemulihan belum diverifikasi. Layout React selebihnya, aset desain, kode runner bawaan, serta implementasi internal dependency tidak dibaca penuh; status “siap produksi” belum dapat diberikan.
