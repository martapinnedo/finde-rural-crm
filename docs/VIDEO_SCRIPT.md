# Video script (3 minutes, sharing your screen)

> Tip: the video can be in English or Spanish, whatever your course requires. Below, the English version.

**0:00–0:20 · The business and the problem** (home page)
"Finde Rural books weekend getaways to rural cottages. Customers arrive through the website, by phone or WhatsApp,
and through the newsletter, and each system thinks they are a different person. There were 764 rows; they are
406 people, and only 259 of them can be emailed."

**0:20–1:10 · One person, three sources resolved into one** (Contacts → search "Moreno", or open /contactos/32)
"This is Mario, CRM ID 32. That number was minted by the CRM: it is not his email or his phone. Down here are the
rows exactly as they arrived: a web booking with his email in mixed case, two phone bookings with the mobile
written with spaces and the city in capitals, and a newsletter sign-up. Each row says which rule linked it: web and
newsletter by email, phone by mobile. Above, his derived attributes: bookings, spend, favourite area. And you can
see he unsubscribed from the newsletter, so he has no consent."

**1:10–2:10 · The identity rule, from memory, with the code closed** (Identity rule page)
"Five passes, strongest signal first. One: same normalised email. Two: if there is no email, same mobile. Three:
same mobile but different emails: I merge but I flag it, and the old ID is not deleted, it points at the new one,
so it can be undone. Four: same name and same city with nothing else in common: **I do not merge**, it goes to
review, because two Lucía Garcías from Madrid can be two people and merging them mixes histories and consent.
Five: if nothing matches, it is a new contact and I count it.
Before comparing I normalise: lower case, no spaces, the mobile without +34. And if a value cannot be read, I
leave it empty; I never guess."
(Show one case: contact #3, a flagged merge with two emails.)

**2:10–2:50 · One quality number and what to do about it** (Data quality page)
"43% of the base, 175 people, has done nothing in two years. What the business should do: run the reactivation
segment for those with consent, with a maximum of two emails, and stop counting whoever does not respond as a
customer."
(Optional: in Segments, load the reactivation template, see 126, save, reopen and export.)

**2:50–3:00 · Close**
"Consent lives in the database, not in a checkbox, so no audience can skip it."
