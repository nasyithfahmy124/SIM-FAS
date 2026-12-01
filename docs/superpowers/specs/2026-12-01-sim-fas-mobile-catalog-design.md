# SIM-FAS Responsive Dashboard and Facility Catalog Design

## Intent

Make the SIM-FAS login, registration, user dashboard, and admin dashboard comfortable to use on phones and desktops. Let campus users browse real facilities, check whether a room is occupied for a chosen interval, select a room, and continue the existing booking workflow. Let admins attach a room photo while editing facility data.

## Audience and outcome

- Students and campus organizations use phones to find and book rooms.
- Admin staff review schedules and maintain facility records on desktop or mobile.
- Success means the layouts fit common mobile widths without horizontal page overflow, navigation remains reachable, room selection is backed by current database data, and existing booking submission behavior is preserved.

## Design direction

Reading this as: a campus facility service for students and administrators, in SIM-FAS's existing navy and institutional-blue visual language, dial ENERGY 2 / RHYTHM 2 / MOTION 1.

- Keep the current navy, blue, white, and slate palette because the supplied SIM-FAS references already establish that identity.
- Keep the existing type and component treatment. Use spacing and panel hierarchy to distinguish navigation, booking, and facility data rather than introducing a new visual system.
- Use a single searchable facility-card pattern in both the booking form and catalog view so room details and availability remain consistent.
- Use a slide-over drawer on narrow screens because the dashboard has multiple navigation destinations and logout must remain reachable without consuming the initial viewport.
- Keep motion to short drawer and state transitions for orientation; honor reduced-motion preferences.
- Show availability only after a valid start and end time have been entered. Before that, use an explicit prompt instead of implying a room is free.

## Goals

1. Make the login and registration pages fit narrow screens without clipped fields or overflow.
2. Add accessible mobile menu buttons, close controls, and backdrops to both dashboards. Preserve desktop sidebars.
3. Keep dashboard headers visible without obscuring page content, and make tables and modal content usable on small screens.
4. Add a user-facing facility catalog view with search, campus filters, room details, photos with category-specific fallbacks, and a booking action.
5. Replace the booking form's room dropdown with the same facility catalog. Preserve the selected facility through the existing submission flow.
6. Query availability through an authenticated, narrow Supabase RPC that returns only conflicting facility IDs for the requested interval. Keep the existing database conflict trigger as final enforcement.
7. Let admins set a facility cover photo by uploading an image to the existing `facility-photos` bucket or entering an image URL, and persist the URL in `facilities.photos`.
8. Preserve the existing ticket ID sequence fix, file-upload-before-booking order, and insert-return behavior.

## Non-goals

- Redesigning authentication, approval rules, or booking policy.
- Replacing the existing CSS with Tailwind or adding a UI framework.
- Exposing booking owners, activity names, or other booking details to users browsing availability.
- Managing a multi-photo gallery. The facility editor changes the cover photo while preserving any remaining existing photo entries.
- Claiming live Supabase changes are applied. The schema update must be run in the Supabase SQL Editor by an authorized operator.

## Approaches considered

1. **Query bookings directly from the user dashboard.** Rejected because `schema.sql` restricts booking reads to the current user, so the results would be incomplete and could invite broader RLS permissions that expose personal data.
2. **Add a narrow availability RPC.** Selected by the user. The function accepts a time interval and returns only facility IDs with overlapping bookings in `menunggu_verifikasi` or `disetujui` status. It does not return booking IDs, user IDs, names, organizations, or activity details.
3. **Check conflicts only during submission.** Rejected as the sole behavior because it cannot show live availability in the catalog. The existing trigger remains the authoritative protection when a booking is submitted.

## Interaction outline

- The user catalog and booking form share the same room search, campus filters, facility cards, availability state, and selected-room behavior.
- Choosing a room from the catalog opens the existing booking modal with that room selected. Choosing a room in the modal keeps the selection and moves the form to the date/time and proposal fields.
- With no valid interval, cards prompt the user to enter a schedule. While the RPC is pending, cards show a checking state. The returned busy facility IDs receive a conflict state and cannot be selected. A selected room that becomes busy must be changed before submission.
- The mobile drawer opens from a keyboard-operable menu button, closes from its close button, backdrop, Escape, or after navigation, and leaves dashboard logout available inside the drawer.
- The admin photo field accepts either one image file or a URL. An uploaded file uses the existing bucket and obtains a public URL before the facility write. Editing without a new photo preserves current photos.

## Constraints and data

- Pages are static HTML with page-specific CSS and inline ES modules. Supabase client and auth configuration live in `js/supabase-config.js`.
- `facilities.photos` is JSONB with `{ url, label }` objects. `facility-photos` is configured as public-read and admin-write in `schema.sql`.
- Booking RLS currently allows users to read only their own rows. The new RPC must be granted only to authenticated users and return the minimum occupancy signal.
- Booking intervals use half-open overlap semantics consistent with the existing `check_booking_conflict()` trigger: existing start is before requested end and existing end is after requested start.
- No local facility image assets were found during initial inspection. Category fallbacks will be honest local illustrations/placeholders, while stored room photos remain the preferred source.
- Existing local changes to `dashboard-user.html`, `schema.sql`, and `tests/booking-ticket-id.test.mjs` must be preserved.

## Validation

- Focused Node tests cover the availability predicate, category fallback selection, and the RPC's least-privilege result shape.
- Existing booking ticket tests remain green.
- Browser verification covers the relevant mobile and desktop breakpoints, drawer open/close and navigation, room search/filter/selection, availability states, booking submission regression, admin image URL/upload branches, and browser console errors.
- SQL syntax and live RLS behavior cannot be confirmed unless the schema is applied to a Supabase instance. Report this limitation clearly.
