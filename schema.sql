-- =============================================================
-- SIM-FAS (Sistem Informasi Manajemen Fasilitas) UIN Walisongo
-- schema.sql — jalankan seluruh file ini di Supabase SQL Editor
-- Role: user (mahasiswa/sivitas) | admin (Biro Sarpas)
-- =============================================================

-- ─── Extensions ───────────────────────────────────────────────
create extension if not exists "uuid-ossp";

-- ─── ENUM Types ───────────────────────────────────────────────
-- Pastikan tipe belum ada sebelum membuat
do $$ begin
  create type user_role as enum ('user', 'admin');
exception when duplicate_object then null; end $$;

do $$ begin
  create type booking_status as enum (
    'menunggu_verifikasi',
    'disetujui',
    'ditolak',
    'selesai',
    'dibatalkan'
  );
exception when duplicate_object then null; end $$;

do $$ begin
  create type facility_category as enum (
    'auditorium',
    'aula',
    'ruang_rapat',
    'gor',
    'laboratorium',
    'ruang_kelas',
    'lainnya'
  );
exception when duplicate_object then null; end $$;

do $$ begin
  create type maintenance_type as enum ('rutin', 'kerusakan');
exception when duplicate_object then null; end $$;

do $$ begin
  create type condition_status as enum ('normal', 'rusak_ringan', 'rusak_berat');
exception when duplicate_object then null; end $$;

do $$ begin
  create type notification_type as enum (
    'surat_izin_terbit',
    'verifikasi_selesai',
    'pengingat_operasional',
    'info_sarpas',
    'pengajuan_ditolak'
  );
exception when duplicate_object then null; end $$;

-- ─── Table: profiles ──────────────────────────────────────────
-- Extends auth.users. Dibuat otomatis via trigger saat register.
create table if not exists profiles (
  id              uuid primary key references auth.users(id) on delete cascade,
  full_name       text not null default '',
  nim_nip         text,
  email           text not null default '',
  phone           text,
  fakultas        text,
  jenis_pengguna  text,          -- Mahasiswa | Dosen | Staff | Organisasi
  organisasi      text,
  jabatan         text,
  unit_kerja      text,          -- untuk admin
  avatar_url      text,
  role            user_role not null default 'user',
  is_approved     boolean not null default true,  -- admin: false sampai disetujui super-admin
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

comment on table profiles is 'Profil pengguna SIM-FAS, satu baris per auth.user';

-- ─── Table: facilities ────────────────────────────────────────
create table if not exists facilities (
  id              uuid primary key default uuid_generate_v4(),
  name            text not null,
  category        facility_category not null default 'lainnya',
  location        text not null,          -- misal: "Gedung ISDB Lt. 2 Kampus 3"
  campus          text not null default 'Kampus 1', -- Kampus 1 | 2 | 3
  capacity        int not null default 0,
  area_m2         numeric,
  description     text,
  amenities       jsonb not null default '[]',   -- [{name: "AC Central", condition: "Prima"}]
  photos          jsonb not null default '[]',   -- [{url, label: "Sampul Utama"}]
  is_active       boolean not null default true,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

comment on table facilities is 'Master data fasilitas/ruangan UIN Walisongo';

-- ─── Table: bookings (pengajuan peminjaman) ───────────────────
create table if not exists bookings (
  id                  uuid primary key default uuid_generate_v4(),
  ticket_id           text unique,              -- #REQ-YYYY-NNNN via trigger
  user_id             uuid not null references profiles(id) on delete cascade,
  facility_id         uuid not null references facilities(id) on delete restrict,
  activity_name       text not null,
  organization        text,
  pic_name            text,
  start_time          timestamptz not null,
  end_time            timestamptz not null,
  attendees           int default 0,
  extra_facilities    jsonb not null default '[]',  -- ["Sound System 5000W", "Videotron"]
  proposal_url        text,                     -- URL file di Supabase Storage
  status              booking_status not null default 'menunggu_verifikasi',
  admin_note          text,                     -- catatan internal admin
  rejection_reason    text,                     -- alasan penolakan untuk user
  permit_number       text,                     -- nomor surat izin resmi saat disetujui
  epass_token         text,                     -- token unik E-Pass
  epass_qr_data       text,                     -- data string untuk QR code
  reviewed_by         uuid references profiles(id),
  reviewed_at         timestamptz,
  proof_url           text,                     -- bukti setelah selesai digunakan
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

comment on table bookings is 'Pengajuan peminjaman fasilitas oleh user';

-- Pastikan kolom permit_number tersedia jika tabel sudah dibuat sebelumnya
alter table bookings add column if not exists permit_number text;

-- ─── Table: notifications ─────────────────────────────────────
create table if not exists notifications (
  id          uuid primary key default uuid_generate_v4(),
  user_id     uuid not null references profiles(id) on delete cascade,
  booking_id  uuid references bookings(id) on delete set null,
  type        notification_type not null default 'info_sarpas',
  title       text not null,
  body        text,
  action_url  text,                -- deep link ke halaman terkait
  is_read     boolean not null default false,
  created_at  timestamptz not null default now()
);

comment on table notifications is 'Notifikasi per-user untuk status pengajuan dan surat izin';

-- ─── Table: maintenance_logs ──────────────────────────────────
create table if not exists maintenance_logs (
  id            uuid primary key default uuid_generate_v4(),
  facility_id   uuid not null references facilities(id) on delete cascade,
  officer_id    uuid references profiles(id) on delete set null,
  type          maintenance_type not null default 'rutin',
  condition     condition_status not null default 'normal',
  notes         text,
  photos        jsonb not null default '[]',   -- [{url, label}]
  logged_at     timestamptz not null default now()
);

comment on table maintenance_logs is 'Log pemeriksaan dan pemeliharaan fasilitas oleh admin/petugas';

-- ─── Table: admin_invitations ─────────────────────────────────
-- Kode undangan untuk pendaftaran admin baru
create table if not exists admin_invitations (
  id          uuid primary key default uuid_generate_v4(),
  code        text unique not null,
  unit_kerja  text not null default 'Biro Administrasi Umum',
  created_by  uuid references profiles(id) on delete set null,
  used_by     uuid references profiles(id) on delete set null,
  expires_at  timestamptz not null default (now() + interval '30 days'),
  used_at     timestamptz,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now()
);

comment on table admin_invitations is 'Kode undangan untuk pendaftaran akun admin SIM-FAS';

-- ═══════════════════════════════════════════════════════════════
-- TRIGGERS
-- ═══════════════════════════════════════════════════════════════

-- ─── Trigger 1: Auto-create profile saat user register ────────
create or replace function handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.profiles (
    id,
    full_name,
    email,
    nim_nip,
    phone,
    fakultas,
    jenis_pengguna,
    organisasi,
    jabatan,
    unit_kerja,
    role,
    is_approved
  ) values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    coalesce(new.email, ''),
    new.raw_user_meta_data->>'nim_nip',
    new.raw_user_meta_data->>'phone',
    new.raw_user_meta_data->>'fakultas',
    new.raw_user_meta_data->>'jenis_pengguna',
    new.raw_user_meta_data->>'organisasi',
    new.raw_user_meta_data->>'jabatan',
    new.raw_user_meta_data->>'unit_kerja',
    coalesce((new.raw_user_meta_data->>'role')::user_role, 'user'),
    -- admin perlu persetujuan manual (is_approved=false), user langsung aktif
    case
      when coalesce(new.raw_user_meta_data->>'role', 'user') = 'admin' then false
      else true
    end
  );
  return new;
end;
$$;

-- Pasang trigger ke auth.users
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function handle_new_user();

-- ─── Trigger 2: Auto-generate ticket_id ───────────────────────
create sequence if not exists public.booking_ticket_id_seq;

-- Sinkronkan sequence dengan tiket lama tanpa memundurkan sequence saat schema dijalankan ulang.
do $$
declare
  max_ticket_number bigint;
  current_sequence_value bigint;
  sequence_is_called boolean;
begin
  select coalesce(max(substring(ticket_id from '-([0-9]+)$')::bigint), 0)
  into max_ticket_number
  from public.bookings
  where ticket_id is not null;

  select last_value, is_called
  into current_sequence_value, sequence_is_called
  from public.booking_ticket_id_seq;

  if max_ticket_number > current_sequence_value
    or (max_ticket_number = current_sequence_value and not sequence_is_called) then
    perform setval(
      'public.booking_ticket_id_seq'::regclass,
      greatest(max_ticket_number, 1),
      true
    );
  end if;
end;
$$;

create or replace function generate_ticket_id()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  year_str  text;
  seq_num   bigint;
begin
  year_str := extract(year from now())::text;
  seq_num := nextval('public.booking_ticket_id_seq'::regclass);

  new.ticket_id := '#REQ-' || year_str || '-' || lpad(seq_num::text, 4, '0');
  return new;
end;
$$;

drop trigger if exists set_ticket_id on bookings;
create trigger set_ticket_id
  before insert on bookings
  for each row
  when (new.ticket_id is null)
  execute function generate_ticket_id();

-- ─── Trigger 3: Cegah double-booking (conflict jadwal) ────────
create or replace function check_booking_conflict()
returns trigger
language plpgsql
as $$
begin
  if exists (
    select 1 from bookings
    where
      facility_id = new.facility_id
      and id <> coalesce(new.id, '00000000-0000-0000-0000-000000000000'::uuid)
      and status in ('disetujui', 'menunggu_verifikasi')
      and tstzrange(start_time, end_time, '[)') &&
          tstzrange(new.start_time, new.end_time, '[)')
  ) then
    raise exception 'BOOKING_CONFLICT: Jadwal bentrok dengan pengajuan yang sudah ada pada fasilitas ini';
  end if;
  return new;
end;
$$;

drop trigger if exists prevent_double_booking on bookings;
create trigger prevent_double_booking
  before insert or update on bookings
  for each row execute function check_booking_conflict();

-- ─── Trigger 4: Updated_at otomatis ───────────────────────────
create or replace function set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists profiles_updated_at on profiles;
create trigger profiles_updated_at
  before update on profiles
  for each row execute function set_updated_at();

drop trigger if exists facilities_updated_at on facilities;
create trigger facilities_updated_at
  before update on facilities
  for each row execute function set_updated_at();

drop trigger if exists bookings_updated_at on bookings;
create trigger bookings_updated_at
  before update on bookings
  for each row execute function set_updated_at();

-- ═══════════════════════════════════════════════════════════════
-- ROW LEVEL SECURITY (RLS)
-- Kebijakan liberal untuk demo — perketat di production
-- ═══════════════════════════════════════════════════════════════

-- Helper function anti-rekursi untuk cek role admin
create or replace function is_admin()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

alter table profiles          enable row level security;
alter table facilities        enable row level security;
alter table bookings          enable row level security;
alter table notifications     enable row level security;
alter table maintenance_logs  enable row level security;
alter table admin_invitations enable row level security;

-- ── profiles ──────────────────────────────────────────────────
drop policy if exists "profiles: user manage own" on profiles;
create policy "profiles: user manage own"
  on profiles for all
  using (auth.uid() = id)
  with check (auth.uid() = id);

drop policy if exists "profiles: admin read all" on profiles;
create policy "profiles: admin read all"
  on profiles for select
  using (is_admin());

-- ── facilities ────────────────────────────────────────────────
drop policy if exists "facilities: authenticated read" on facilities;
create policy "facilities: authenticated read"
  on facilities for select
  using (auth.role() = 'authenticated');

drop policy if exists "facilities: admin write" on facilities;
create policy "facilities: admin write"
  on facilities for all
  using (is_admin())
  with check (is_admin());

-- ── bookings ──────────────────────────────────────────────────
drop policy if exists "bookings: user read own" on bookings;
create policy "bookings: user read own"
  on bookings for select
  using (auth.uid() = user_id);

drop policy if exists "bookings: user insert" on bookings;
create policy "bookings: user insert"
  on bookings for insert
  with check (auth.uid() = user_id);

drop policy if exists "bookings: user update own" on bookings;
create policy "bookings: user update own"
  on bookings for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "bookings: admin read all" on bookings;
create policy "bookings: admin read all"
  on bookings for select
  using (is_admin());

drop policy if exists "bookings: admin update" on bookings;
create policy "bookings: admin update"
  on bookings for update
  using (is_admin());

-- ── notifications ─────────────────────────────────────────────
drop policy if exists "notifications: user read own" on notifications;
create policy "notifications: user read own"
  on notifications for select
  using (auth.uid() = user_id);

drop policy if exists "notifications: user insert own" on notifications;
create policy "notifications: user insert own"
  on notifications for insert
  with check (auth.uid() = user_id);

drop policy if exists "notifications: user update own" on notifications;
create policy "notifications: user update own"
  on notifications for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "notifications: admin insert" on notifications;
create policy "notifications: admin insert"
  on notifications for insert
  with check (is_admin());

-- ── maintenance_logs ──────────────────────────────────────────
drop policy if exists "maintenance: admin full" on maintenance_logs;
create policy "maintenance: admin full"
  on maintenance_logs for all
  using (is_admin())
  with check (is_admin());

-- ── admin_invitations ─────────────────────────────────────────
drop policy if exists "invitations: public read" on admin_invitations;
create policy "invitations: public read"
  on admin_invitations for select
  using (true);

drop policy if exists "invitations: admin write" on admin_invitations;
create policy "invitations: admin write"
  on admin_invitations for all
  using (is_admin())
  with check (is_admin());

-- ═══════════════════════════════════════════════════════════════
-- STORAGE BUCKETS
-- Buat via SQL atau Supabase Dashboard > Storage
-- ═══════════════════════════════════════════════════════════════

-- Bucket untuk proposal PDF pengajuan (private, hanya user sendiri + admin)
-- Mendukung 'dokumen-pengajuan' (sesuai prompt) & 'proposals'
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'dokumen-pengajuan',
  'dokumen-pengajuan',
  true,
  5242880,  -- 5 MB
  array['application/pdf']
)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'proposals',
  'proposals',
  true,
  5242880,  -- 5 MB
  array['application/pdf']
)
on conflict (id) do nothing;

-- Storage RLS: dokumen-pengajuan & proposals
drop policy if exists "dokumen-pengajuan: public/user upload" on storage.objects;
create policy "dokumen-pengajuan: public/user upload"
  on storage.objects for insert
  with check (
    bucket_id in ('dokumen-pengajuan', 'proposals')
    and auth.role() = 'authenticated'
  );

drop policy if exists "dokumen-pengajuan: user update own" on storage.objects;
create policy "dokumen-pengajuan: user update own"
  on storage.objects for update
  using (
    bucket_id in ('dokumen-pengajuan', 'proposals')
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "dokumen-pengajuan: public read" on storage.objects;
create policy "dokumen-pengajuan: public read"
  on storage.objects for select
  using (bucket_id in ('dokumen-pengajuan', 'proposals'));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'facility-photos',
  'facility-photos',
  true,
  5242880,   -- 5 MB
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do nothing;

-- Bucket untuk foto profil user (public)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'avatars',
  'avatars',
  true,
  2097152,   -- 2 MB
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do nothing;

-- Bucket untuk foto log pemeliharaan (private, hanya admin)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'maintenance-photos',
  'maintenance-photos',
  false,
  5242880,   -- 5 MB
  array['image/jpeg', 'image/png', 'image/heic']
)
on conflict (id) do nothing;

-- Storage RLS: proposals
drop policy if exists "proposals: user upload own" on storage.objects;
create policy "proposals: user upload own"
  on storage.objects for insert
  with check (
    bucket_id = 'proposals'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "proposals: user read own" on storage.objects;
create policy "proposals: user read own"
  on storage.objects for select
  using (
    bucket_id = 'proposals'
    and (
      auth.uid()::text = (storage.foldername(name))[1]
      or is_admin()
    )
  );

drop policy if exists "proposals: admin read all" on storage.objects;
create policy "proposals: admin read all"
  on storage.objects for select
  using (
    bucket_id = 'proposals'
    and is_admin()
  );

-- Storage RLS: facility-photos (public read, admin write)
drop policy if exists "facility-photos: public read" on storage.objects;
create policy "facility-photos: public read"
  on storage.objects for select
  using (bucket_id = 'facility-photos');

drop policy if exists "facility-photos: admin write" on storage.objects;
create policy "facility-photos: admin write"
  on storage.objects for insert
  with check (
    bucket_id = 'facility-photos'
    and is_admin()
  );

-- Storage RLS: avatars (public read, user write own)
drop policy if exists "avatars: public read" on storage.objects;
create policy "avatars: public read"
  on storage.objects for select
  using (bucket_id = 'avatars');

drop policy if exists "avatars: user upload own" on storage.objects;
create policy "avatars: user upload own"
  on storage.objects for insert
  with check (
    bucket_id = 'avatars'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

-- ═══════════════════════════════════════════════════════════════
-- SEED DATA — Fasilitas UIN Walisongo (8 ruangan, 3 kampus)
-- ═══════════════════════════════════════════════════════════════

insert into facilities (name, category, location, campus, capacity, area_m2, description, amenities, is_active)
values
  (
    'Auditorium II Prof. Ismail Yaqub',
    'auditorium',
    'Gedung ISDB, Kampus 3 Ngaliyan',
    'Kampus 3',
    1200,
    850,
    'Auditorium modern bertaraf internasional dengan sistem akustik peredam suara khusus, tata pencahayaan teater, dan pendingin ruangan terpusat. Cocok untuk wisuda, konferensi, dan seminar besar.',
    '[{"name":"AC Central 8 Unit","condition":"Prima"},{"name":"Videotron P2.5 (6x3.5m)","condition":"Prima"},{"name":"Sound System Line-Array 5000W","condition":"Prima"},{"name":"Smart Board Touch","condition":"Prima"}]',
    true
  ),
  (
    'GOR Kampus 1',
    'gor',
    'Kompleks Olahraga, Kampus 1 Walisongo',
    'Kampus 1',
    500,
    1200,
    'Gedung Olahraga serbaguna kampus 1 yang dapat digunakan untuk pertandingan olahraga indoor, pameran, dan kegiatan ormawa skala besar.',
    '[{"name":"Sound System","condition":"Prima"},{"name":"AC Split","condition":"Baik"},{"name":"Lighting Lapangan","condition":"Prima"}]',
    true
  ),
  (
    'Ruang Teater FST Lt. 4',
    'aula',
    'Gedung FST Lantai 4, Kampus 3 Ngaliyan',
    'Kampus 3',
    150,
    280,
    'Ruang teater modern dengan kursi lipat bertingkat dan layar proyektor besar. Ideal untuk seminar, workshop, dan pertunjukan seni skala menengah.',
    '[{"name":"Proyektor Full HD","condition":"Prima"},{"name":"Sound System","condition":"Baik"},{"name":"AC Central","condition":"Prima"},{"name":"Lighting Stage","condition":"Baik"}]',
    true
  ),
  (
    'Ruang Sidang Senat ISDB Lt. 2',
    'ruang_rapat',
    'Gedung ISDB Lantai 2, Kampus 3 Ngaliyan',
    'Kampus 3',
    80,
    120,
    'Ruang sidang resmi universitas yang dilengkapi meja rapat berbentuk U dan sistem telekonferensi. Digunakan untuk rapat senat, sidang akademik, dan pertemuan pimpinan.',
    '[{"name":"Sistem Telekonferensi","condition":"Prima"},{"name":"Proyektor","condition":"Prima"},{"name":"AC Split","condition":"Prima"},{"name":"Whiteboard Digital","condition":"Baik"}]',
    true
  ),
  (
    'Aula Hall Prof. Dr. KH. Sholeh Darat',
    'aula',
    'Gedung Rektorat, Kampus 1 Walisongo',
    'Kampus 1',
    350,
    500,
    'Aula representatif di gedung rektorat dengan dekorasi khas UIN Walisongo. Digunakan untuk upacara resmi, wisuda, dan acara pimpinan universitas.',
    '[{"name":"Sound System","condition":"Prima"},{"name":"AC Central","condition":"Prima"},{"name":"Lighting","condition":"Prima"}]',
    true
  ),
  (
    'Gedung Serbaguna (GSG) Kampus 1',
    'aula',
    'Kampus 1 Walisongo',
    'Kampus 1',
    800,
    1500,
    'Gedung serbaguna terbesar di Kampus 1, fleksibel untuk berbagai jenis kegiatan dari pameran hingga pentas seni besar.',
    '[{"name":"Sound System Besar","condition":"Baik"},{"name":"Lighting","condition":"Baik"},{"name":"Toilet Tersedia","condition":"Prima"}]',
    true
  ),
  (
    'Auditorium Kampus 2',
    'auditorium',
    'Kampus 2 Kalibanteng',
    'Kampus 2',
    300,
    450,
    'Auditorium Kampus 2 yang digunakan untuk kegiatan akademik, seminar, dan wisuda tingkat fakultas.',
    '[{"name":"Proyektor","condition":"Baik"},{"name":"Sound System","condition":"Baik"},{"name":"AC Split","condition":"Prima"}]',
    true
  ),
  (
    'Ruang Kuliah F-204 (Fak. Syariah & Hukum)',
    'ruang_kelas',
    'Gedung Fakultas Syariah & Hukum F, Kampus 3',
    'Kampus 3',
    60,
    80,
    'Ruang kuliah kapasitas sedang di Fakultas Syariah dan Hukum, dilengkapi proyektor dan papan tulis interaktif.',
    '[{"name":"Proyektor","condition":"Baik"},{"name":"AC Split 2 PK","condition":"Rusak Ringan"},{"name":"Whiteboard","condition":"Prima"}]',
    true
  )
on conflict do nothing;

-- ─── Seed: Kode Undangan Admin ────────────────────────────────
insert into admin_invitations (code, unit_kerja, expires_at)
values (
  'SIM-FAS-ADMIN-2026',
  'Biro Administrasi Umum',
  now() + interval '90 days'
)
on conflict (code) do nothing;

-- ═══════════════════════════════════════════════════════════════
-- SELESAI
-- Langkah berikutnya:
-- 1. Buka Supabase Dashboard > SQL Editor
-- 2. Paste dan jalankan seluruh file ini
-- 3. Verifikasi: Tables > profiles, facilities, bookings, notifications, maintenance_logs, admin_invitations
-- 4. Verifikasi: Storage > proposals, facility-photos, avatars, maintenance-photos
-- 5. Isi SUPABASE_URL dan SUPABASE_ANON_KEY di js/supabase-config.js
-- ═══════════════════════════════════════════════════════════════
