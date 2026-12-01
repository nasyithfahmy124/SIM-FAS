# SIM-FAS UIN Walisongo (Sistem Informasi Manajemen Fasilitas)

Aplikasi web portal perizinan dan manajemen fasilitas kampus UIN Walisongo Semarang, mendukung alur peminjaman 100% digital tanpa cetak kertas fisik (*Green Campus Excellence*).

Aplikasi ini dibangun menggunakan arsitektur **HTML5, CSS3 kustom (tanpa framework), Vanilla JavaScript modern (ES Modules)**, dan backend terintegrasi **Supabase** (PostgreSQL, Auth, Real-Time RLS, Storage Buckets).

---

## 🚀 Fitur Utama

### 👤 Role Pengguna (Mahasiswa & Ormawa)
- **Ringkasan Dashboard:** Sambutan personal, 3 kartu status metrik (*Peminjaman Aktif*, *Total Disetujui*, *Perlu Revisi*), dan daftar pengajuan real-time.
- **Formulir Ajukan Peminjaman:** 
  - 3 bagian terstruktur: Data Kegiatan, Pilihan Fasilitas Kampus, Dokumen Pendukung.
  - **Validasi SOP H-3:** Menolak reservasi otomatis jika tanggal kurang dari 3 hari.
  - **Deteksi Anti-Bentrok Jadwal:** Memeriksa ketersediaan jam & ruangan di database secara langsung sebelum submit.
  - **Upload Proposal:** Dukungan file PDF (maks. 5 MB) ke bucket `dokumen-pengajuan`.
- **Pelacakan Pengajuan Aktif:** Stepper 4 tahap (*Pengajuan Masuk* → *Validasi Fakultas* → *Biro Sarpras* → *Terbit E-Pass*).
- **E-Pass Digital:** QR Code terenkripsi via `QRCode.js` untuk ditunjukkan ke petugas di lokasi.
- **Surat Izin Resmi Berkop UIN Walisongo:** Pratinjau surat resmi berkop Kementerian Agama & UIN Walisongo dengan QR Code TTE (Tanda Tangan Elektronik) + fitur Cetak & **Unduh PDF** via `html2pdf.js`.
- **Jadwal Saya:** Kalender bulanan personal dengan penanda tanggal kegiatan.
- **Riwayat & Arsip:** Pencarian, alasan penolakan petugas, tombol ajukan ulang, dan **Ekspor Excel (.xlsx)** via `SheetJS`.
- **Pusat Notifikasi & Integrasi WhatsApp:** Tautan bantuan ke nomor layanan Sarpras.

### 🛡️ Role Administrator (Biro Sarpras)
- **Dashboard & KPI Metrik Real-Time:** Menampilkan jumlah pengajuan perlu review, izin terbit, total fasilitas, dan tren utilisasi.
- **Verifikasi & Persetujuan (Split-Screen):**
  - Panel penampil berkas proposal PDF pemohon.
  - Panel data kelayakan teknis, indikator slot kosong/bentrok, dan catatan keputusan admin.
  - Aksi **Setujui:** Otomatis menerbitkan `permit_number` resmi (`B-XXXX/Un.10.3/R.3/KS.01/10/2026`) dan mengirim notifikasi ke user.
  - Aksi **Tolak:** Validasi wajib mengisi alasan penolakan dan mengirim notifikasi revisi ke user.
- **Manajemen Data Master Fasilitas (CRUD):** Tambah gedung baru, edit spesifikasi, hapus, dan tombol switch status operasional (*Tersedia* / *Tidak Tersedia*).
- **Master Kalender:** Visualisasi okupansi seluruh ruangan di 3 kampus (Kampus 1, Kampus 2, Kampus 3).
- **Laporan & Analitik:** Agregasi utilisasi ormawa/fakultas serta ekspor data ke format **Excel (.xlsx)** dan **CSV**.

---

## 🛠️ Langkah Setup Supabase

1. Buat project baru di [Supabase Dashboard](https://supabase.com).
2. Buka menu **SQL Editor** pada project Supabase Anda.
3. Salin seluruh isi file [`schema.sql`](./schema.sql) dan jalankan (**Run**). Skrip ini otomatis membuat:
   - Tipe data ENUM & tabel: `profiles`, `facilities`, `bookings`, `notifications`, `maintenance_logs`, `admin_invitations`.
   - Triggers otomatis pembuatan profil saat register, nomor tiket unik `#REQ-YYYY-NNNN`, dan validasi anti-bentrok.
   - Kebijakan Row Level Security (RLS) dan Storage Buckets (`dokumen-pengajuan`, `facility-photos`, `avatars`).
   - Data awal (*Seed Data*) 8 fasilitas utama UIN Walisongo dan kode registrasi admin (`SIM-FAS-ADMIN-2026`).
4. Buka menu **Project Settings** > **API**:
   - Salin **Project URL**
   - Salin **anon public key**
5. Buka file [`js/supabase-config.js`](./js/supabase-config.js) dan isi nilainya:
   ```javascript
   const SUPABASE_URL = 'https://your-project-id.supabase.co';
   const SUPABASE_ANON_KEY = 'eyJhbGciOi...';
   ```

---

## 🌐 Cara Deploy ke Vercel

Karena aplikasi ini berarsitektur murni statis tanpa dependensi build compiler, deploy dapat dilakukan dalam hitungan detik:

### Opsi 1: Deploy via Vercel CLI (Direkomendasikan)
1. Buka terminal di folder project `sim-fas`:
   ```bash
   npx vercel
   ```
2. Ikuti instruksi pada layar (tekan Enter untuk opsi default).
3. Untuk deployment production:
   ```bash
   npx vercel --prod
   ```

### Opsi 2: Deploy via GitHub & Vercel Dashboard
1. Buat repositori baru di GitHub dan lakukan push:
   ```bash
   git init
   git add .
   git commit -m "feat: sim-fas uin walisongo siap deploy"
   git branch -M main
   git remote add origin https://github.com/USERNAME/REPO_NAME.git
   git push -u origin main
   ```
2. Buka [Vercel Dashboard](https://vercel.com/new).
3. Import repositori GitHub Anda.
4. Pada bagian **Framework Preset**, pilih **Other** (atau biarkan kosong).
5. Klik **Deploy**.

---

## 📁 Struktur File Proyek

```text
sim-fas/
├── index.html              # Halaman Login (Pilihan Pengguna / Admin)
├── register.html           # Halaman Pendaftaran Akun (Pengguna & Admin via kode undangan)
├── lupa-kata-sandi.html    # Halaman Pemulihan Kata Sandi & Countdown kirim ulang
├── dashboard-user.html     # Aplikasi Lengkap Role Pengguna (Dashboard, Peminjaman, E-Pass, Surat PDF, Kalender)
├── dashboard-admin.html    # Aplikasi Lengkap Role Admin (Review Berkas, Approve/Reject, Master Fasilitas, Laporan)
├── schema.sql              # Skema database, trigger, RLS, dan seed data Supabase
├── vercel.json             # Konfigurasi routing & header keamanan Vercel
├── js/
│   └── supabase-config.js  # Konfigurasi koneksi Supabase & helper autentikasi
├── css/
│   ├── auth.css            # Desain split-screen login, register, lupa sandi
│   ├── user-dashboard.css  # Desain portal pengguna UIN Walisongo
│   └── admin-dashboard.css # Desain portal admin Sarpras
└── ui_referensi/           # Desain referensi UI 95%+ akurat
```

© 2026 Biro Administrasi Umum, Perencanaan dan Keuangan — UIN Walisongo Semarang.
