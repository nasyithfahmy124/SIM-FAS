// ============================================================
// js/supabase-config.js
// Konfigurasi koneksi Supabase untuk SIM-FAS UIN Walisongo
//
// CARA PENGISIAN:
//   1. Buka https://supabase.com/dashboard > pilih project Anda
//   2. Klik Settings (ikon gear) > API
//   3. Salin "Project URL" ke SUPABASE_URL di bawah
//   4. Salin "anon public" key ke SUPABASE_ANON_KEY di bawah
//   5. Simpan file ini — JANGAN commit key ini ke repo publik
// ============================================================

// ── Isi kedua variabel ini sebelum menjalankan aplikasi ──────
const SUPABASE_URL = 'https://buonervbprsbazsgvscs.supabase.co';
const SUPABASE_ANON_KEY = 'sb_publishable_TuHl_o9xXoZqJbyZHKDNGw_xpy7mtBt';

// ── Validasi konfigurasi (akan error di konsol jika lupa isi) ─
if (
  SUPABASE_URL.includes('https://buonervbprsbazsgvscs.supabase.co') ||
  SUPABASE_ANON_KEY.includes('Ysb_publishable_TuHl_o9xXoZqJbyZHKDNGw_xpy7mtBt')
) {
  console.error(
    '[SIM-FAS] Supabase belum dikonfigurasi.\n' +
    'Buka js/supabase-config.js dan isi SUPABASE_URL serta SUPABASE_ANON_KEY.'
  );
}

// ── Inisialisasi client Supabase (dari CDN ESM) ───────────────
import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm';

export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: {
    // Simpan sesi di localStorage agar tidak logout saat refresh
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: true,
  },
});

// ── Helper: dapatkan profil user yang sedang login ────────────
export async function getCurrentProfile() {
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) return null;

  const { data: profile, error } = await supabase
    .from('profiles')
    .select('*')
    .eq('id', user.id)
    .single();

  if (error) {
    console.error('[SIM-FAS] Gagal memuat profil:', error.message);
    return null;
  }
  return profile;
}

// ── Helper: cek apakah user sudah login ───────────────────────
export async function isAuthenticated() {
  const { data: { session } } = await supabase.auth.getSession();
  return !!session;
}

// ── Helper: redirect berdasarkan role ─────────────────────────
export async function redirectByRole() {
  const profile = await getCurrentProfile();
  if (!profile) {
    window.location.href = 'index.html';
    return;
  }
  if (profile.role === 'admin') {
    window.location.href = 'dashboard-admin.html';
  } else {
    window.location.href = 'dashboard-user.html';
  }
}

// ── Helper: guard halaman (panggil di awal setiap halaman) ────
// Contoh: await requireRole('user');
export async function requireRole(requiredRole) {
  const profile = await getCurrentProfile();
  if (!profile) {
    window.location.href = 'index.html';
    return null;
  }
  if (profile.role !== requiredRole) {
    // Redirect ke dashboard yang sesuai role-nya
    if (profile.role === 'admin') {
      window.location.href = 'dashboard-admin.html';
    } else {
      window.location.href = 'dashboard-user.html';
    }
    return null;
  }
  return profile;
}

// ── Helper: format tanggal ke bahasa Indonesia ─────────────────
export function formatTanggal(isoString, options = {}) {
  if (!isoString) return '-';
  return new Date(isoString).toLocaleDateString('id-ID', {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
    ...options,
  });
}

// ── Helper: format jam (09:00 WIB) ───────────────────────────
export function formatJam(isoString) {
  if (!isoString) return '-';
  return new Date(isoString).toLocaleTimeString('id-ID', {
    hour: '2-digit',
    minute: '2-digit',
    timeZone: 'Asia/Jakarta',
  }) + ' WIB';
}

// ── Helper: label status booking ──────────────────────────────
export function getStatusLabel(status) {
  const map = {
    menunggu_verifikasi: { label: 'Menunggu Verifikasi', color: '#D97706', bg: '#FEF3C7' },
    disetujui: { label: 'Disetujui', color: '#16A34A', bg: '#DCFCE7' },
    ditolak: { label: 'Ditolak', color: '#DC2626', bg: '#FEE2E2' },
    selesai: { label: 'Selesai Digunakan', color: '#64748B', bg: '#F1F5F9' },
    dibatalkan: { label: 'Dibatalkan', color: '#9333EA', bg: '#F3E8FF' },
  };
  return map[status] || { label: status, color: '#64748B', bg: '#F1F5F9' };
}

export { SUPABASE_URL, SUPABASE_ANON_KEY };
