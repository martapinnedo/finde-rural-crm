# AI log

**Tool used:** Claude (Anthropic), as a coding and writing assistant.
**What for:** generating the synthetic data, writing the SQL and the screens, and drafting the documentation.
**What I decided:** the business, what a customer is (whoever books, not the other guests), the three sources, the pass-4 rule and the consent rule.

## 1. What I asked for and got straight away
- The data generator with deliberate defects and the exact list of defects (`data/DEFECTOS.md`).
- The normalisation functions in SQL, which return null instead of guessing.
- The contacts and data quality screens.

## 2. What it got confidently wrong, and how I noticed
- **"Works locally" was not "works when published".** On the live Vercel site, the Data quality page showed "This page couldn't load", even though the data was in Supabase (406 contacts). The AI had assumed the tables could be read through the API, but in new Supabase projects they have no permissions by default. I caught it by opening the published site, and we fixed it with a `grant` to `service_role` (now in `01_schema.sql`).
- **The journey had nobody in it.** The "first trip, no second" template was built with a 3-month window and returned **0 people**. The AI presented it as ready to use. Looking at the count on screen I saw it was empty: almost everyone who books only once does it by phone and has no consent. We widened it to 12 months (7 people) and I turned it into a finding.
- **The new Next.js version** came with an option (`cacheComponents`) that broke every page with a 500 error. The generated code followed older conventions. It showed up when opening the app locally, and the option was switched off.
- **The counts had to be checked**: I did not accept "406 contacts" until I compared it with the ground truth (398 real people + 8 kept apart on purpose by pass 4).

## 3. What I wrote or fixed myself
- I chose the business and decided what a customer is: the person who books, not the other guests.
- I set up Supabase and Vercel myself, loaded the data and connected them, I signed up myself.
- When the live site failed, I checked Supabase, saw the 406 contacts were there, and ran the permission fix that made it work.
- I tested the site on my phone and checked that the exported CSV had exactly 126 rows, the same number shown on screen.
- I noticed some names appear in capitals ("RUBEN", "MARIA") because the most recent source is the phone log. I decided to leave it: the CRM should not silently "correct" data

## 4. One thing I now understand that I did not before
I now understand why the email cannot be the customer ID. People change it, couples share it, and our phone bookings do not have one at all. The CRM needs its own ID, and the email is only a way to find someone. I also understand why matching people by name alone is dangerous: two "Lucía García" from Madrid can be two different people.
