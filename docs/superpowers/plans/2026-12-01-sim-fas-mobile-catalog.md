# SIM-FAS Responsive Dashboard and Facility Catalog Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deliver consistent mobile and desktop layouts across SIM-FAS entry and dashboard pages, with a facility catalog, privacy-preserving availability checks, and admin photo support.

**Architecture:** Keep the existing static HTML, page-specific CSS, and Supabase client. Add a narrow authenticated RPC for availability, a small pure facility helper module for photos and display states, and reuse one catalog renderer for the user dashboard's catalog and booking form. Keep the existing database conflict trigger authoritative.

**Tech Stack:** HTML, CSS, browser ES modules, Supabase JS, PostgreSQL, Node.js built-in test runner.

**Spec:** `docs/superpowers/specs/2026-12-01-sim-fas-mobile-catalog-design.md`

## Global Constraints

- Keep the current navy and institutional-blue SIM-FAS visual language.
- Do not add a UI framework or other dependency.
- The availability RPC returns only conflicting facility IDs and is executable only by authenticated users.
- Do not expose booking owners, activity names, organizations, booking IDs, or schedule details through availability.
- Keep the existing ticket ID sequence fix, file-upload-before-booking order, and insert-return behavior.
- The user catalog must not imply availability before valid start and end times are provided.
- Keep all interactive controls keyboard-operable, visibly focused, and usable at mobile widths.
- Use local category-specific fallback illustrations when a facility has no saved photo.
- Do not claim that a schema change is live until it is applied to Supabase.

## Review Focus

- RPC failure or unauthenticated calls must not result in rooms being shown as available; test the error and authentication guards in Task 1 and Task 3.
- A rejected or completed booking must not block a room, while an overlapping pending or approved booking must; test the exact statuses and interval boundaries in Task 1.
- Empty, malformed, or unsupported facility photo data must choose a valid category fallback without breaking card rendering; test empty and unknown-category photos in Task 2.
- A stale availability response must not overwrite the latest selected interval; test request ordering in Task 3.
- Mobile drawer overlays must not trap the page after close, and keyboard Escape must close them; test drawer state and verify by browser interaction in Task 4.

---

### Task 1: Adding a Private Availability RPC

**Files:**
- Modify: `schema.sql`
- Test: `tests/facility-availability-rpc.test.mjs`

**Interfaces:**
- Produces: `public.get_conflicting_facility_ids(p_start_time timestamptz, p_end_time timestamptz)`, returning only `facility_id uuid` rows.
- Consumes: `bookings.facility_id`, `bookings.status`, `bookings.start_time`, `bookings.end_time`, and `auth.uid()`.

- [ ] **Step 1: Write the failing tests**

Add these tests:
- `availability RPC returns only conflicting facility IDs`
- `availability RPC restricts execution to authenticated users`
- `availability RPC uses the booking overlap and active-status rules`

Assert the SQL function returns only a facility ID, checks the user is authenticated, uses the half-open overlap comparison (`start_time < requested_end` and `end_time > requested_start`), filters `menunggu_verifikasi` and `disetujui`, revokes execution from `PUBLIC`, and grants execution to `authenticated`.

- [ ] **Step 2: Run tests and verify the expected failure**

Run: `node --test tests\facility-availability-rpc.test.mjs`
Expected: FAIL because the availability function and grants do not exist yet.

- [ ] **Step 3: Implement the RPC in `schema.sql`**

Create a stable `SECURITY DEFINER` function with a fixed `search_path`, fully qualified table/function references, and a validated non-empty interval. Raise an error for unauthenticated or invalid calls. Return distinct conflicting facility IDs only. Revoke default execution and grant it to `authenticated`.

- [ ] **Step 4: Run the tests**

Run: `node --test tests\facility-availability-rpc.test.mjs`
Expected: PASS for all three tests.

- [ ] **Step 5: Commit**

```powershell
git add schema.sql tests\facility-availability-rpc.test.mjs
git commit -m "feat: add private facility availability lookup" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

### Task 2: Adding Tested Facility Display Helpers

**Files:**
- Create: `js/facility-catalog.js`
- Create: `assets/facility-fallbacks/auditorium.svg`
- Create: `assets/facility-fallbacks/aula.svg`
- Create: `assets/facility-fallbacks/ruang_rapat.svg`
- Create: `assets/facility-fallbacks/gor.svg`
- Create: `assets/facility-fallbacks/laboratorium.svg`
- Create: `assets/facility-fallbacks/ruang_kelas.svg`
- Create: `assets/facility-fallbacks/lainnya.svg`
- Test: `tests/facility-catalog.test.mjs`

**Interfaces:**
- Produces: `getFacilityPhotoUrl(facility) -> string`, `mergeFacilityPhotos(existingPhotos, coverPhoto) -> photo[]`, and `getFacilityAvailability(facilityId, busyFacilityIds, loading) -> state`.
- Consumes: Supabase `facilities.photos` JSONB entries shaped as `{ url, label }`, `facility_category`, and the availability RPC's facility IDs.

- [ ] **Step 1: Write the failing tests**

Add these tests:
- `saved cover photo is preferred over a category fallback`
- `every facility category maps to a local fallback image`
- `unknown category maps to the fallback image for lainnya`
- `malformed or empty photo data falls back without throwing`
- `replacing a cover photo preserves remaining photos`
- `availability helper distinguishes checking, conflict, and available states`

- [ ] **Step 2: Run tests and verify the expected failure**

Run: `node --test tests\facility-catalog.test.mjs`
Expected: FAIL because the helper module and category assets do not exist.

- [ ] **Step 3: Implement the helper module and fallback illustrations**

Use the saved first photo URL when present, map all seven enum categories to local SVGs, and fall back to `lainnya` for missing or unknown categories. Keep the helper independent of the DOM and Supabase client. Use distinct, restrained category illustrations with explicit SVG dimensions and labels.

- [ ] **Step 4: Run the tests**

Run: `node --test tests\facility-catalog.test.mjs`
Expected: PASS for all six tests.

- [ ] **Step 5: Commit**

```powershell
git add js\facility-catalog.js assets\facility-fallbacks tests\facility-catalog.test.mjs
git commit -m "feat: add facility catalog display helpers" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

### Task 3: Building the User Facility Catalog and Booking Picker

**Files:**
- Modify: `dashboard-user.html`
- Modify: `css/user-dashboard.css`
- Test: `tests/user-facility-catalog.test.mjs`
- Consumes: Task 1 availability RPC and Task 2 helper exports.

**Interfaces:**
- Consumes: `get_conflicting_facility_ids` with `{ p_start_time, p_end_time }`; helper exports from `js/facility-catalog.js`.
- Produces: `data-view="katalog"` and a shared renderer for the catalog view and booking form; selected facility is kept in `#in-facility-id`.

- [ ] **Step 1: Write the failing tests**

Add these tests:
- `catalog and booking picker both render data-backed facility cards`
- `campus and search filters narrow the facility list`
- `booking picker invokes the availability RPC with the selected interval`
- `latest availability request wins over an earlier response`
- `selecting a room updates the existing booking facility field`
- `availability errors are shown and never become an available state`

- [ ] **Step 2: Run tests and verify the expected failure**

Run: `node --test tests\user-facility-catalog.test.mjs`
Expected: FAIL because the catalog view, card renderer, and RPC call are absent.

- [ ] **Step 3: Replace the room dropdown with the shared catalog**

Add a user sidebar destination and catalog section. Render active facilities as searchable, campus-filterable cards with saved photos or category fallbacks, room location, campus, capacity, area, description, amenities, and accessible selection controls. Reuse the renderer inside the booking modal and retain the selected ID in the existing form field.

- [ ] **Step 4: Add schedule-aware availability and selection behavior**

Call the RPC only when both dates are valid and end is after start. Mark cards as checking until the request resolves, ignore stale responses, show conflict only for returned facility IDs, and show an explicit schedule prompt before a valid interval exists. Selecting a room updates the form, summary, and scroll target; selecting from the standalone catalog opens the existing booking modal with that room selected.

- [ ] **Step 5: Preserve the booking submit path**

Keep existing client validation, PDF upload before insert, `.insert().select().single()`, notification handling, and `finally` re-enable behavior. Prevent submit if the selected room is currently marked as conflicting, while retaining the database trigger as the final check.

- [ ] **Step 6: Run tests**

Run: `node --test tests\user-facility-catalog.test.mjs tests\booking-ticket-id.test.mjs`
Expected: PASS for the catalog and existing ticket-ID regression tests.

- [ ] **Step 7: Commit**

```powershell
git add dashboard-user.html css\user-dashboard.css tests\user-facility-catalog.test.mjs
git commit -m "feat: add live facility catalog to user dashboard" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

### Task 4: Making Dashboard Navigation and Content Mobile-Ready

**Files:**
- Modify: `dashboard-user.html`
- Modify: `css/user-dashboard.css`
- Modify: `dashboard-admin.html`
- Modify: `css/admin-dashboard.css`
- Test: `tests\responsive-layout.test.mjs`
- Consumes: Task 3 user catalog navigation.

**Interfaces:**
- Produces: mobile menu buttons, drawer/backdrop/close controls, Escape handling, and responsive dashboard/modal/table layout in both dashboards.
- Consumes: existing sidebar nav actions and the user `switchView()` behavior from Task 3.

- [ ] **Step 1: Write the failing tests**

Add these tests:
- `both dashboards provide accessible mobile drawer controls`
- `both dashboard styles provide a fixed mobile header and drawer states`
- `dashboard modals and tables have bounded mobile layouts`
- `auth styles and dashboard styles include reduced-motion and visible focus rules`

- [ ] **Step 2: Run tests and verify the expected failure**

Run: `node --test tests\responsive-layout.test.mjs`
Expected: FAIL because dashboard drawer controls and mobile styles are incomplete.

- [ ] **Step 3: Add mobile drawer markup and behavior**

Add menu and close buttons with accessible names, a backdrop, and a closeable drawer to both dashboards. Close after navigation, on backdrop click, and on Escape. Keep the existing logout button in the user and admin navigation. Do not block keyboard focus or page scrolling after closing.

- [ ] **Step 4: Add responsive dashboard CSS**

At narrow widths, keep the topbar compact, show `SIM-FAS`, truncate profile names, hide secondary profile labels, position content below the header, and slide the sidebar in as a drawer. Make data tables horizontally scrollable and modals `95vw` wide with scrollable content and a `90vh` maximum height. Preserve desktop layouts and add reduced-motion handling.

- [ ] **Step 5: Run tests**

Run: `node --test tests\responsive-layout.test.mjs`
Expected: PASS for both dashboards' drawer, modal, table, focus, and reduced-motion checks.

- [ ] **Step 6: Commit**

```powershell
git add dashboard-user.html dashboard-admin.html css\user-dashboard.css css\admin-dashboard.css tests\responsive-layout.test.mjs
git commit -m "fix: make dashboard navigation responsive" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

### Task 5: Adding Admin Facility Photo Upload and URL Support

**Files:**
- Modify: `dashboard-admin.html`
- Modify: `css/admin-dashboard.css`
- Test: `tests\admin-facility-photos.test.mjs`
- Consumes: Task 2 `mergeFacilityPhotos(existingPhotos, coverPhoto)` and `facility-photos` storage bucket.

**Interfaces:**
- Consumes: helper photo merge behavior and `facilities.photos` JSONB shape.
- Produces: add/edit form support for one uploaded image or URL, stored in the facility photo list.

- [ ] **Step 1: Write the failing tests**

Add these tests:
- `facility form exposes labeled image upload and URL fields`
- `facility save uploads to facility-photos and stores the public URL`
- `facility save accepts a URL without uploading`
- `editing without a new photo preserves existing photos`
- `photo validation rejects unsupported types and files over five megabytes`

- [ ] **Step 2: Run tests and verify the expected failure**

Run: `node --test tests\admin-facility-photos.test.mjs`
Expected: FAIL because the form and save handler do not manage facility photos.

- [ ] **Step 3: Add accessible photo controls and edit preview**

Add a labeled image file input and URL input with a preview of the current cover. Allow both photo fields to be blank, but reject saving when both have values. Add the missing `laboratorium` category option so the form supports every schema enum value.

- [ ] **Step 4: Store the chosen cover photo**

Validate JPEG, PNG, or WebP up to 5 MB. Upload a file to `facility-photos`, obtain its public URL, or use the entered URL. Put the cover first in `photos`, preserve remaining entries, and preserve the existing list when editing without a replacement. Restore button state and show actionable errors on failure.

- [ ] **Step 5: Run tests**

Run: `node --test tests\admin-facility-photos.test.mjs tests\facility-catalog.test.mjs`
Expected: PASS for upload, URL, preservation, validation, and helper behavior.

- [ ] **Step 6: Commit**

```powershell
git add dashboard-admin.html css\admin-dashboard.css tests\admin-facility-photos.test.mjs
git commit -m "feat: support facility photos in admin editor" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

### Task 6: Finishing Mobile Authentication Layouts

**Files:**
- Modify: `index.html`
- Modify: `register.html`
- Modify: `css/auth.css`
- Test: `tests\responsive-layout.test.mjs`

**Interfaces:**
- Produces: consistent, overflow-free mobile login and registration forms that retain the existing authentication flow.
- Consumes: existing auth CSS tokens, form controls, and responsive split-screen layout.

- [ ] **Step 1: Extend the failing responsive tests**

Add these tests:
- `login and registration avoid hard-coded facility statistics`
- `auth form controls and role selection remain readable at narrow widths`

- [ ] **Step 2: Run tests and verify the expected failure**

Run: `node --test tests\responsive-layout.test.mjs`
Expected: FAIL because both auth pages contain unverified facility counts and narrow-width rules are incomplete.

- [ ] **Step 3: Keep authentication content accurate and responsive**

Replace the repeated unverified facility-count copy with a descriptive, non-numeric statement. Ensure form rows stack cleanly, controls fit a 320px viewport, footers wrap, and focus indicators remain visible. Keep the existing split-screen desktop layout and mobile brand-panel behavior.

- [ ] **Step 4: Run the complete Node test suite**

Run: `node --test`
Expected: PASS for all repository Node tests, including ticket, availability, catalog, responsive layout, and admin photo coverage.

- [ ] **Step 5: Commit**

```powershell
git add index.html register.html css\auth.css tests\responsive-layout.test.mjs
git commit -m "fix: improve mobile authentication layouts" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

## Final Browser Verification

- Run the app locally and check 320px, 390px, 768px, and desktop widths on login, registration, user dashboard, and admin dashboard.
- Click each dashboard menu button, drawer close button, backdrop, logout destination, search/filter, room selection, modal controls, photo picker, and URL input.
- Exercise the catalog with no schedule, a valid free interval, a conflict, and an RPC error. Confirm stale responses cannot change the latest state.
- Submit a booking through the existing PDF upload and insert flow using a Supabase mock; confirm the returned ticket is used and the submit control always re-enables.
- Confirm no horizontal page overflow and no console errors. Browser tests against live Supabase are outside the local test environment.

## Completion Contract

- Each task's named test command runs and passes after its implementation.
- `node --test` passes after Task 6.
- Browser verification records the behavior of each new interaction and reports any live Supabase limitation.
- The SQL function is checked into `schema.sql`, but must be applied to the user's Supabase database separately.
