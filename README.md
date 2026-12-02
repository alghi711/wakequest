# WakeQuest — Smart Alarm & Morning Routine

**WakeQuest** adalah aplikasi alarm pintar dan rutinitas pagi untuk Android bergaya **Neo-Brutalist Pop** yang dirancang **100% lokal & offline (Rp0 biaya server)** — tanpa login, tanpa cloud, tanpa iklan, tanpa langganan, dan tanpa API berbayar.

Aplikasi ini membantu pengguna bangun tepat waktu lewat berbagai tantangan interaktif yang dapat digabungkan, lalu mengarahkan pengguna langsung ke checklist rutinitas pagi dan statistik kebiasaan bangun tidur.

---

## Unduh APK Android

Unduh versi terbaru langsung di HP Android:

- **Download Langsung APK:** https://github.com/alghi711/wakequest/releases/latest/download/wakequest-android.apk
- **Halaman Release:** https://github.com/alghi711/wakequest/releases/tag/latest

> **Catatan instalasi:** Aktifkan *"Izinkan dari sumber ini / Install unknown apps"* saat memasang APK. Setelah aplikasi dibuka, masuk ke ikon **Pengaturan & Izin** (kanan atas) untuk mengaktifkan izin **Notifikasi**, **Exact Alarm**, **Layar Penuh (Full-Screen Intent)**, dan **Pengecualian Hemat Baterai** agar alarm berbunyi andal saat layar terkunci.

---

## Fitur Utama

### 1. Manajemen Alarm & Quick Alarm
- **Smart Alarm:** Buat beberapa alarm dengan pengaturan jam, hari pengulangan, label, suara bawaan/audio lokal, pola getaran, Gentle Wake, Smart Snooze, dan Wake-up Check.
- **Quick Alarm:** Buat alarm cepat berdasarkan durasi (preset cepat atau kustom 1 menit – 23 jam 59 menit) lengkap dengan hitung mundur langsung.

### 2. Enam Tantangan Bangun & Gabung Tantangan
- **Math Challenge:** Soal matematika dengan tingkat kesulitan yang dapat disesuaikan (`Mudah`, `Sedang`, `Sulit`).
- **Memory Challenge:** Mengingat urutan angka/warna secara bertahap.
- **Puzzle Challenge:** Menyelesaikan puzzle geser (*sliding puzzle*) yang terjamin *solvable*.
- **Typing Challenge:** Mengetik ulang kalimat motivasi dengan akurat.
- **QR Challenge (Offline):** Memindai QR Code lokal yang sudah didaftarkan sebelumnya (misal ditempel di meja kerja/kamar mandi).
- **Photo Challenge (Offline):** Memfoto objek target tertentu menggunakan pengenalan gambar lokal di perangkat.
- **Challenge Combination:** Gabungkan beberapa tantangan secara berurutan dalam satu alarm, lengkap dengan pengaturan urutan, kebijakan wajib/opsional, dan mode simulasi.

### 3. Keandalan Alarm & Keselamatan Pengguna
- **Native Android Scheduling:** Menggunakan `AlarmManager.setAlarmClock(...)` (tahan mode Doze dengan ikon alarm sistem), `AlarmForegroundService` (`mediaPlayback`), dan `BootRescheduleReceiver` (penjadwalan ulang otomatis setelah restart, ganti waktu, atau ganti zona waktu).
- **Gentle Wake & Batas Volume Aman:** Volume alarm meningkat bertahap hingga batas aman global agar tidak mengejutkan.
- **Smart Snooze & Wake-up Check:** Batasi durasi serta jumlah maksimal snooze, plus konfirmasi bangun tidur beberapa menit setelah alarm dimatikan.
- **Emergency Stop Tanpa Syarat:** Tombol **Hentikan Darurat** selalu dapat diakses kapan saja tanpa harus menyelesaikan tantangan dan **tidak pernah** menggunakan overlay intrusif (`SYSTEM_ALERT_WINDOW` / kiosk / `lockTaskMode`), sehingga akses fungsi darurat perangkat tetap 100% aman.

### 4. Rutinitas Pagi, Statistik & Pengaturan
- **Morning Routine:** Checklist aktivitas pagi yang dapat ditambah/ubah/hapus serta sesi checklist interaktif langsung setelah alarm dimatikan.
- **Alarm Statistics:** Riwayat waktu bangun 7 hari terakhir, tingkat keberhasilan tantangan, jumlah snooze, dan penanda penggunaan Emergency Stop.
- **Pengaturan & Panduan Izin:** Wizard panduan izin Android, pemantau perubahan izin otomatis saat aplikasi *resume*, preferensi bawaan snooze/volume, serta **Mode Tema** (`Terang`, `Gelap`, `Ikuti Sistem`) dengan pratinjau langsung.

---

## Arsitektur & Tech Stack

- **UI & State:** Flutter (Material 3 / `material_ui`), desain Neo-Brutalist Pop
- **Native Android:** Kotlin (`AlarmScheduler`, `AlarmForegroundService`, `AlarmReceiver`, `BootRescheduleReceiver`, `PermissionChecker`, `CameraVisionBridge`, `MainActivity`)
- **Database Lokal:** SQLite (`sqflite`) dengan 16 tabel terversi (skema v10) dan foreign key aktif
- **Prinsip Privasi:** 100% offline-first — seluruh data alarm, target QR/foto, rutinitas, dan statistik tersimpan lokal di perangkat

---

## Menjalankan & Menguji Secara Lokal

```bash
# 1. Pasang dependensi Flutter
flutter pub get

# 2. Jalankan static analysis dan seluruh test suite (204 unit & widget tests)
flutter analyze
flutter test

# 3. Build APK Android release
flutter build apk --release
```

APK otomatis di-build dan dipublikasikan ke GitHub Releases melalui workflow `.github/workflows/build-apk.yml` setiap kali ada push ke branch `main`.
