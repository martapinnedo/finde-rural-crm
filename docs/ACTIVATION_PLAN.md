# Activation plan · Finde Rural

Every audience comes from the **Segments** screen (templates included). Only people with email consent get in:
that filter cannot be removed. The counts are today's and change on their own as new data arrives, because the
rule is saved, not the list.

## Segment 1 · Reactivation: "9 months without a trip"

- **Brief row:** "Consented, no interaction in nine months → reactivation".
- **Rule:** at least 1 booking, the last one more than 9 months ago, with consent. **126 people today.**
- **What we do:** an email with the new cottages in **their favourite area** (a derived attribute).
- **Stop rule:** at most 2 emails. Whoever opens neither goes on a 6-month suppression list.

## Segment 2 · Conversion: "on the newsletter, never booked"

- **Brief row:** "Prospect with consent who never bought → conversion sequence".
- **Rule:** stage = Prospect, with consent. **98 people today** (105 prospects minus 7 who unsubscribed).
- **What we do:** 3 emails with getaways in their area of interest. This is the **only** audience where a discount makes sense (10% off the first booking).

## (Extra) Top 10% by value: early access

- **Rule:** spend in the top 10% and a booking in the last 18 months. **15 people.**
- **What we do:** **no discount**. They can book new cottages 48 hours before anyone else. It costs nothing and protects margin.

## Journey trigger · "First trip, no second"

- **Brief row:** "First purchase 30 days ago, no second → onboarding sequence".
- **Event that starts it:** **30 days after the arrival date** of a person's first booking.
- **Who enters:** contacts with exactly 1 booking and email consent. (The CRM template shows the audience for the last 12 months: 7 people today.)
- **Who is excluded:** anyone who already has a second booking (they leave the journey as soon as they book); anyone without consent or who unsubscribes; anyone in the identity review queue (we are not sure who they are).
- **Control group:** 10% of those who enter, chosen by contact ID (IDs ending in 0), **receive nothing**.
- **How we will know it worked:** % with a second booking within 90 days, treated group vs control group. If the difference is not clear, the journey is not worth running.
- **Sequence:** day 30, "how was your getaway?" + 3 similar cottages in their area; day 45, cottages for next season; end.

**Finding:** of the 23 people with a single booking in the last 12 months, only 7 gave consent. Most booked by
phone, where we do not ask for it. Fixing that (asking for email and permission on phone bookings) is worth more
than any campaign.
