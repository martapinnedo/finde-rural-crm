# Data model · Finde Rural

## What a customer is

**A person who books, or who has shown interest (newsletter) and has not booked yet.** Customers and prospects
live in the same `contact` table, told apart by `lifecycle_stage`. Deliberate decision: the other guests on a
booking are not contacts (we have neither their details nor their consent).

## Tables

| Table | One row is | Key | Important fields |
|---|---|---|---|
| `source_web` | one web booking, as it arrived | `raw_id` | reserva_id, nombre, email, telefono, ciudad, casa, date (yyyy-mm-dd), amount, acepta_comunicaciones |
| `source_telefono` | one phone/WhatsApp booking | `raw_id` | id_llamada, nombre_cliente, movil, ciudad, casa, date (dd/mm/yyyy), amount. **No email** |
| `source_newsletter` | one newsletter sign-up | `raw_id` | suscripcion_id, email, zona_interes, fecha_alta, estado (alta/baja). **No name or mobile** |
| `contact` | one person | `contact_id` (minted by the CRM) | email_norm, phone_norm, name, city, lifecycle_stage, consent_email, consent_date, **merged_into** |
| `contact_source_link` | one source row resolved into one person | `link_id` | contact_id, source_name, source_row_id, match_pass, match_method, match_score |
| `interaction` | one thing the person did | `interaction_id` | contact_id, occurred_at, type, amount_eur, channel, area |
| `review_queue` | one pass-4 doubt | `review_id` | contact_id, candidate_id, reason, status |
| `segment` | one audience saved as a rule | `segment_id` | name, criteria (JSON) |
| `casa` | one cottage (business layer) | `casa_codigo` | name, area |

## Relationships and cardinality

- One contact has **many** interactions; one interaction belongs to **exactly one** contact.
- One contact has **many** source links; one source row resolves to **at most one** contact (`unique (source_name, source_row_id)`).
- The source tables **never** point at a contact directly, only through `contact_source_link`, because linking is a decision and decisions get recorded.
- A merged contact points at its survivor through `merged_into` (0..1); a survivor can have several merged contacts.
- A booking interaction points at **one** cottage; a cottage has many bookings.

## Why the identifier is not the email

People change email; a couple shares one; one person uses two (12 cases in our data); and the phone source has
none at all. The email is an **attribute used to find** someone, not their name.

## Normalisation (before comparing; the original rows are never changed)

- **Email:** trim, lower-case, must look like `name@domain.tld` or it becomes null. We do NOT strip Gmail dots or `+tags`.
- **Mobile:** digits only, remove `34`/`0034`, must leave 9 digits starting with 6 or 7, or it becomes null.
- **Name:** no accents, lower case, single spaces; if it contains digits (a phone typed into the name field) it becomes null.
- **Dates:** accepts `yyyy-mm-dd` and `dd/mm/yyyy`; anything else becomes null.

## Identity rule: five passes, in order, with their counts

| Pass | Rule | Confidence | Action | Result |
|---|---|---|---|---|
| 1 | Exact normalised email | High (1.0) | Linked automatically | 616 rows → 364 contacts |
| 2 | No email, exact normalised mobile | High (0.95) | Linked automatically | 82 rows |
| 3 | Same mobile, different emails | Medium | Merged and flagged; the loser keeps `merged_into` | 12 merges |
| 4 | Same name + city, no email or mobile in common | Low | **Not merged**: own contact + review queue | 8 rows |
| 5 | Nothing matched | — | New contact (one per mobile, or one per row if none) | 58 rows → 46 contacts |

**Of 764 source rows: 616 resolved on email, 82 on mobile, 12 merges flagged, 8 queued for review and 58 matched
nothing → 406 distinct people.** This matches the ground truth in `data/DEFECTS.md` (398 real people + 8 that we
deliberately keep apart = 406).

The routine is **idempotent**: running it again creates nothing (each pass only looks at rows without a link).

## Derived attributes (computed, never typed in)

In the `contact_profile` view: number of bookings (frequency), total spend (value), first and last booking
(recency), days since last booking, **favourite area** (the most repeated one) and the source they first came through.
The lifecycle stage is also computed: Prospect (0 bookings), Customer (1), Repeat (2 or more) and Lapsed (last
booking more than 18 months ago).

## Consent

The **latest event wins**: a "yes" on the web form or a newsletter sign-up grants it; an unsubscribe removes it.
No written consent is collected by phone, so phone bookings do not count. Without a usable email there is no
email consent. The filter lives inside the SQL function `segment_members`: no segment and no export can skip it.

## Reachability (which channel we may use)

- **Email:** only if the contact has a usable email **and** email consent. This is the only marketing channel.
- **Mobile:** known for many contacts, but no marketing consent is collected by phone, so it is used for service messages only (booking confirmations), never for campaigns.
- Contacts with neither a usable email nor a usable mobile (6 today) cannot be reached at all.
