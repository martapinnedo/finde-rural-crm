# Finde Rural · CRM

**Live site:** https://finde-rural-crm.vercel.app · All data is **fictional**.

## The business and the problem

Finde Rural is a small agency that books weekend getaways to rural cottages in the mountains around central
Spain. Its customers come back several times a year, but they arrive through three channels that do not talk to
each other: **web bookings**, **bookings by phone or WhatsApp**, and a **"tell me about new cottages" newsletter**.
The same person can appear three times with different details, so the agency does not know how many customers it
really has, who its loyal ones are, or who it is legally allowed to email. Without a single source of truth it
cannot tell the people who always go to the mountains that a new cottage has opened there, or win back someone
who took one trip and never returned.

**What the CRM solves:** 764 rows from three systems turn out to be **406 people**, and only **259** (63.8%)
have given us permission to email them.

## The model in one picture

```
 source_web ──────┐                                          ┌─ interaction (bookings, sign-ups, unsubscribes)
 source_telefono ─┼─► contact_source_link ─► CONTACT (CRM ID) ┤
 source_newsletter┘   (which row is who, and why)            └─ review_queue (doubts: never auto-merged)
                                                segment (rules as JSON) ──► live list
```
Full detail: [docs/DATA_MODEL.md](docs/DATA_MODEL.md), and visually on the live site under **Data model**.

## The identity rule in five lines

1. **Same normalised email** → same person (high confidence). 616 rows.
2. **No email, same normalised mobile** → same person (high). 82 rows.
3. **Same mobile, different emails** → merged and flagged (medium). 12 merges; the old ID points at the survivor.
4. **Same name and city, nothing else in common** → **not merged**, queued for manual review (low). 8 rows.
5. **Nothing matched** → new contact, and counted. 58 rows.

Every person's ID is minted by the CRM. Email and mobile are used to find someone, never as their key.

## The six data quality numbers

| Number | Value | Out of |
|---|---|---|
| Contacts with a usable email | 352 (86.7%) | 406 contacts |
| Contacts with consent | 259 (63.8%) | 406 contacts |
| Duplicates found and merged | 358 (46.9%) | 764 source rows |
| Source rows left unresolved | 66 (8.6%) | 764 source rows (58 no match + 8 in review) |
| No interaction in 24 months | 175 (43.1%) | 406 contacts |
| Reachable on no channel | 6 (1.5%) | 406 contacts |

**What the business should do:** 175 people (43%) have not done anything in two years. Before paying to keep
storing them, run the reactivation segment for those with consent, with a hard stop after two emails, and stop
counting the rest as customers.

## Activation

Two segments and one journey trigger: [docs/ACTIVATION_PLAN.md](docs/ACTIVATION_PLAN.md).

## What I would build next

- A screen to resolve the review queue (accept or reject a merge) and to undo a merge.
- Double opt-in for consent, and a re-permission campaign for old consents.
- Capture the email on phone bookings (identity capture): today that is the source with no email at all.

## How it is built

Next.js + Tailwind on Vercel, Postgres on Supabase. All SQL is in `supabase/`, the data in `data/` (with the exact
list of injected defects in `data/DEFECTS.md`) and the scripts that generate it in `scripts/`. AI use is declared
in [docs/AI_LOG.md](docs/AI_LOG.md).

### Reproduce it
1. In Supabase → SQL Editor, run `supabase/00_setup_completo.sql` (or 01, 02, 03 in order, then `select run_identity_resolution();`).
2. Environment variables: `NEXT_PUBLIC_SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` (server-side only).
3. `npm install && npm run dev`.

> Note: the business data and some database column names are in Spanish because the business is in Spain
> (e.g. `reserva` = booking, `zona` = area, `consentimiento` = consent).
