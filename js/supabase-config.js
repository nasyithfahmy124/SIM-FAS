// ============================================================
// js/supabase-config.js
// Konfigurasi koneksi Supabase untuk SIM-FAS UIN Walisongo
// ============================================================

const SUPABASE_URL = 'https://buonervbprsbazsgvscs.supabase.co';
const SUPABASE_ANON_KEY = 'sb_publishable_TuHl_o9xXoZqJbyZHKDNGw_xpy7mtBt';

// ── Validasi konfigurasi ─────────────────────────────────────
if (!SUPABASE_URL || !SUPABASE_ANON_KEY || SUPABASE_URL.includes('YOUR_PROJECT')) {
  console.error(
    '[SIM-FAS] Supabase belum dikonfigurasi.\n' +
    'Buka js/supabase-config.js dan isi SUPABASE_URL serta SUPABASE_ANON_KEY.'
  );
}

// ── Inisialisasi client Supabase (dari CDN ESM) ───────────────
import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm';

export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: {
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
    .maybeSingle();

  if (error) {
    console.error('[SIM-FAS] Gagal memuat profil:', error.message);
    return null;
  }

  // Fallback otomatis: jika akun ada di Auth tapi belum ada di tabel profiles
  if (!profile) {
    const meta = user.user_metadata || {};
    const newProfile = {
      id: user.id,
      full_name: meta.full_name || user.email.split('@')[0],
      email: user.email,
      nim_nip: meta.nim_nip || null,
      phone: meta.phone || null,
      fakultas: meta.fakultas || null,
      jenis_pengguna: meta.jenis_pengguna || 'Mahasiswa',
      organisasi: meta.organisasi || null,
      jabatan: meta.jabatan || null,
      unit_kerja: meta.unit_kerja || null,
      role: meta.role === 'admin' ? 'admin' : 'user',
      is_approved: true,
    };

    const { data: inserted, error: insertError } = await supabase
      .from('profiles')
      .upsert(newProfile)
      .select()
      .single();

    if (insertError) {
      console.error('[SIM-FAS] Gagal membuat profil otomatis:', insertError.message);
      return null;
    }
    return inserted;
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
export async function requireRole(requiredRole) {
  const profile = await getCurrentProfile();
  if (!profile) {
    window.location.href = 'index.html';
    return null;
  }
  if (profile.role !== requiredRole) {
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

// ── Helper: escape HTML untuk mencegah XSS / broken markup ────
export function escapeHtml(str) {
  if (str === null || str === undefined) return '';
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export { SUPABASE_URL, SUPABASE_ANON_KEY };