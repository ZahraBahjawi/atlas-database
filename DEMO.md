# Atlas — Demo Script

A click-by-click walk-through for the in-class presentation. Total
runtime: 8–10 minutes. Hits every functional requirement, every M:N
relationship, and the key normalization talking points.

---

## Pre-demo checklist (do 5 minutes before)

- [ ] PostgreSQL is running (check pgAdmin connects).
- [ ] `sample_data.sql` has been loaded recently — verify by opening
  the home page and confirming the counters show 10 plants, 12 compounds,
  5 proteins, 29 simulations.
- [ ] You're signed out (so the demo can start with login).
- [ ] Browser zoom is 110–125 % so the audience can read the screen.
- [ ] Have pgAdmin open on a second tab, connected to the `atlas`
  database, ready to show a SQL query.

---

## Part 1 — Setting the stage (1 min)

Open the home page (signed out). The hero says "Atlas is alive — Please
sign in or register to start cataloging."

> **Talking points:**
> - "Currently AUI researchers store molecular and docking data in
>   separate Excel sheets — there's no way to cross-reference projects."
> - "Atlas replaces that with a structured, multi-user database that
>   centralizes plants, compounds, proteins, and docking results in one
>   queryable system."

---

## Part 2 — FR-a: Authentication (1 min)

Click **Sign in** → enter your credentials → submit.

> **Talking points:**
> - "Per BR-2 in our normalization report, password hashes are *not*
>   stored on the business `researcher` table. They live in a separate
>   `app_credential` table that the application owns."
> - "We use bcrypt with per-row salts. The hashes start with `$2b$`."

The navbar now shows your name, role, and four navigation tabs:
**Plants, Compounds, Proteins, Docking, Search efficacy**.

---

## Part 3 — FR-b: Plant catalog with M:N regions (1.5 min)

Click **Plants** in the navbar. Show the 10 pre-seeded plants with their
collection regions joined as a comma-separated list.

> "Notice the *Regions* column. Each plant has one or more regions —
> that's the PLANT_REGION bridge table resolving the 1NF violation we
> caught in our normalization report (the original `Region_Found` was a
> single delimited string)."

Click **Add plant**. Fill in:

| Field | Value |
|---|---|
| Scientific name | `Mentha pulegium` |
| Common name | `Pennyroyal` |
| Conservation status | `Least Concern` |
| Regions | check **Rif** and **Middle Atlas** |

Click **Save plant**. You land back on the catalog with the green flash
banner and the new plant visible.

> "One transaction inserted one row in `plant` and two rows in
> `plant_region` — atomic, all-or-nothing."

---

## Part 4 — Show the M:N as raw SQL (1 min)

Switch to pgAdmin's Query Tool. Paste:

```sql
SELECT p.plt_scientific_name, r.reg_name
FROM   plant         p
JOIN   plant_region pr ON pr.plt_id = p.plt_id
JOIN   region        r ON r.reg_id  = pr.reg_id
ORDER BY p.plt_scientific_name, r.reg_name;
```

Press F5.

> "Each plant–region pairing is one row. That's the bridge table doing
> its job — and it's what made the schema 1NF-compliant after we fixed
> the multi-valued attribute."

---

## Part 5 — FR-c: Log a docking simulation (1.5 min)

Back in the browser, click **Docking** → **Log simulation**.

> "This is the screen where a researcher records the result of a
> computational docking run. The researcher field is set automatically
> from the logged-in user — that's BR-8: exactly one researcher per
> simulation."

Fill in:
- **Compound:** Argan triterpenoid
- **Target protein:** 1B41 — Acetylcholinesterase
- **Software tool:** AutoDock Vina 1.2.5
- **Score:** `-9.2`
- **Notes:** "Strong binding pose at active-site gorge."

Submit. The list view shows the new entry at the top, score in green
(because ≤ −8 = strong binding).

> "The score is range-checked both by WTForms client-side and by a
> Postgres CHECK constraint — typical Vina range is −25 to 5 kcal/mol.
> Long-term, the goal is to upload a protein and ligand structure,
> have the app run Vina as a background job, and store the result
> directly. For now, manual entry."

---

## Part 6 — FR-d: The compound-efficacy query (2 min, *the showpiece*)

Click **Search efficacy**.

Pick **1B41 — Acetylcholinesterase** and threshold `-7.0`. Click Search.

You'll see ~5 hits. Highlight the table:

> - **Compound** column — what bound.
> - **Source plant(s)** — joined via `plant_compound`. So we can trace
>   "this compound came from this Moroccan plant."
> - **Score** — sorted ascending; strongest binders first.
> - **Software** — versioned; reproducibility per BR-9.
> - **Researcher** — accountability.

Then say:

> "This single page joins six tables: `docking_simulation` to
> `compound`, `protein`, `software_tool`, `researcher`, and through
> `plant_compound` to `plant`. It's the one query the proposal calls
> out as FR-d, and it's the killer use-case for the database — going
> from 'we have a target protein for Alzheimer's' to 'these five
> Moroccan-plant compounds bound it strongly enough to investigate
> further' in two clicks."

Tighten the threshold to `-9.0` and re-submit.

> "Now we see only one hit — Oleuropein from Olea europaea, score −9.18.
> That's our top lead from the seed data."

Show the URL contains `?protein_id=N&threshold=-9.0`.

> "The result page is bookmarkable. A faculty researcher can save a
> specific search and come back to it next semester."

---

## Part 7 — Normalization talking points (1 min)

(Briefly, while the search results are still on screen.)

> "All 13 tables are in 3NF, BCNF, and 4NF.
>
> - **1NF** problems we fixed: `Region_Found` and `Assoc_Disease` were
>   multi-valued strings. Both became M:N bridge tables.
> - **3NF** problems: `Role`, `Extract_Meth`, and `Software_Used` were
>   free-text fields with controlled vocabularies. All became lookup
>   tables.
> - **BCNF**: every entity has a single candidate key, so 3NF and BCNF
>   are equivalent here — we documented the check anyway.
> - **4NF**: no remaining multi-valued dependencies after the bridge
>   extractions."

---

## Part 8 — Q&A primer

Likely questions and tight answers:

**"Why a separate `app_credential` table instead of a column on `researcher`?"**
BR-2: business tables shouldn't store auth state. It also means the
business schema is independent of any auth strategy — we could swap
bcrypt for SAML SSO without touching the normalized core.

**"Why is `EXT_ID` part of PLANT_COMPOUND's PK?"**
BR-6: the same compound from the same plant via two different
extraction methods produces different yields. Without `EXT_ID` in the
PK, those would collapse into one row and lose data.

**"Why do you store `MOLECULAR_WEIGHT` if it's derivable from the formula?"**
Stored-derived attribute. It's the primary numerical filter for
Lipinski's Rule of Five, executed on every compound search. We
documented the source and trade-off in §5.3 of the normalization report.

**"Can two simulations on the same day be distinguished?"**
Yes — `SIM_DATETIME` has timestamp granularity (BR-10). The original
proposal had `DATE` only, which we caught during normalization.

**"Are you running AutoDock Vina inside the app?"**
Currently no — researchers run it offline and record the score.
The architecture is designed to support it: long-term, we'd add a
background job queue (Celery + Redis) and a file-upload step. The
schema doesn't need to change for that.
