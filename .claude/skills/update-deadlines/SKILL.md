---
name: update-deadlines
description: Add, update or remove conference and journal special-issue deadlines on the Fair-ML Deadlines site (_data/conferences.yml). Use this whenever the user mentions a conference, a call for papers (CFP), a submission or abstract deadline, a deadline extension, a new edition of a venue (e.g. "FAccT 2028 is out"), a special issue, or pastes a CFP link or text, even if they don't name the data file. Also use it for bulk refreshes like "check which deadlines are outdated", "fill in missing info", or "check whether FAccT 2028 or other new editions are out".
---

# Updating deadlines

Every listing on the site comes from one file, `_data/conferences.yml`. The home page, the per-conference pages and the `.ics` calendar export are all rendered from it, so a malformed entry can break the countdowns or the calendar for everyone. The goal is an entry that matches its neighbours exactly in style, with facts taken from the official source.

## Workflow

1. **Get the facts from the source.** If the user gives a link or CFP text, read it. If they only name a venue, find the official call for papers on the web. Do not guess dates from memory; deadlines move every year. If a fact can't be confirmed, use a clearly labelled placeholder (see "Unconfirmed information").
2. **Look for an existing entry** with `grep -n "id: <venue><year>" _data/conferences.yml` and also grep the venue title, since past years are a good template (full name, timezone, areas, note style).
3. **Edit the file** by hand with a targeted edit. Don't rewrite the file with a YAML library, which would reflow quotes and comments across all entries. Insert new entries at the top of the list, right after the `---` line, with one blank line between entries. Updated entries stay where they are.
4. **Validate** with the bundled script, passing the ids you touched:
   ```bash
   ruby .claude/skills/update-deadlines/scripts/validate.rb <id> [<id> ...]
   ```
   Fix every error it reports. Run it with no ids to check the whole file.
5. **Build check.** If a Jekyll server is already running for this repo it rebuilds on its own; otherwise run `bundle exec jekyll build --future` and confirm it finishes without errors.
6. **Report** what changed per entry (old → new values for updates) and the source link. Don't commit or push unless the user asks; pushing to `gh-pages` publishes the live site.

## Entry format

Conference, based on the CHIIR 2027 entry (field order matters for consistency, keep it):

```yaml
- title: CHIIR
  year: 2027
  id: chiir2027
  name: ACM SIGIR Conference on Human Information Interaction and Retrieval
  link: https://chiir2027.github.io/
  deadline: '2026-10-15 23:59:00'
  abstract_deadline: '2026-10-08 23:59:00'
  timezone: UTC-12
  start: '2027-03-07 00:00:00'
  date: March 7 - March 11, 2027
  place: Berlin, Germany
  flag: 1F1E9-1F1EA
  cat: conference
  sub: [IR, HCI]
  note: '<b>NOTE</b>: Mandatory abstract deadline on October 8, 2026.'
```

Special issue (no `date`, `place` or `flag`; `start` equals `deadline`):

```yaml
- title: Special Issue on Trustworthy Recommender Systems
  year: 2023
  id: trustworthy-recommender-systems2023
  name: ACM Transactions on Recommender Systems
  link: https://dl.acm.org/pb-assets/static_journal_pages/tors/pdf/TORS-SI-Trustworthy-Recommender-Systems.pdf
  deadline: '2023-02-28 23:59:59'
  start: '2023-02-28 23:59:59'
  timezone: UTC-12
  cat: specialissue
  sub: [AIE, IR]
```

### Field rules

- **title**: the short acronym as the venue uses it (FAccT, ICWSM, CHI). For special issues, the issue's name.
- **year**: the year the conference takes place, not the deadline year. CHI 2027 has its deadline in 2026 and `year: 2027`.
- **id**: lowercase acronym + year, e.g. `chi2027`. Must be unique. For several submission rounds use suffixes like `icwsm2027-r1`, `-r2`.
- **name**: the full official name. Include an ordinal ("50th International ...") only if the venue does.
- **link**: the edition's own page or CFP, not the generic homepage, when one exists.
- **deadline / abstract_deadline / start**: always quoted, format `'YYYY-MM-DD HH:MM:SS'`. Use the full-paper deadline as `deadline`. Add `abstract_deadline` only when an abstract is mandatory, and mention it in the note. `start` is the first day of the conference at `00:00:00`. A deadline that isn't announced at all can be the string `TBA`.
- **timezone**: copy what the CFP says. "Anywhere on Earth"/AoE is `UTC-12`, which is also the default when no zone is given. Fixed offsets are written `UTC+2`, `UTC-7`; named zones use IANA names (`America/Los_Angeles`, `Europe/Berlin`). Don't use abbreviations like PST or CET. They aren't valid for moment.js or the calendar export.
- **date**: human-readable range in the style `June 21 - June 24, 2027` (month repeated on both sides). Use `May 2027 (TBD)` if exact days aren't known.
- **place**: `City, Country`; US venues are `City, State, USA`. Use `Online` for virtual events and omit `flag`.
- **flag**: the OpenMoji code of the country flag, which is the file name of an SVG in `static/img/flags/`. Compute it with `ruby .claude/skills/update-deadlines/scripts/flag_code.rb <ISO country code>` (e.g. `DE` → `1F1E9-1F1EA`, `GB` for the UK).
- **cat**: `conference` or `specialissue` (listed in `_data/categories.yml`).
- **sub**: one or more area codes from `_data/types.yml`: AIE (AI ethics), CSS, DH, NLP, IR, HCI, MD (Economics & Computation), ML, DM, CV. A single code may be bare (`sub: ML`); several go in brackets (`sub: [HCI, CSS]`). Pick the areas the site's audience would filter by, not every topic the venue touches; past editions of the same venue are the best guide. Don't invent new codes. Adding an area means editing `_data/types.yml`, so ask the user first.
- **note** (optional): single-quoted HTML starting with `<b>NOTE</b>: `. Escape apostrophes by doubling them (`last year''s`). Use it for mandatory abstracts, extensions, ACL Rolling Review cycles, placeholders, or other tracks with different deadlines. Keep it to one or two sentences.

## Common tasks

- **Deadline extension:** update `deadline` (and `abstract_deadline` if it moved too), and record it in the note: `Deadline was extended from April 30 to May 10, 2026.` Keep any existing note text.
- **New edition of a known venue:** copy the previous year's entry as a template, insert the new one at the top, and update every field. Never overwrite the old year's entry; past editions stay in the file and show up under past conferences.
- **Unconfirmed information:** if the venue is announced but the deadline isn't, a placeholder based on last year's schedule is acceptable only when the user wants the listing up early. Mark it in the note: `Deadline to be confirmed (placeholder based on last year''s schedule).` Tell the user which values are placeholders.
- **Placeholder now confirmed:** replace the values and remove the "to be confirmed" sentence from the note.
- **Multiple rounds or cycles** (ICWSM rounds, ACL Rolling Review): one entry per round with suffixed ids, or one entry for the relevant cycle with the commitment date explained in the note, following how earlier editions of that venue are listed.
- **Removing:** only remove an entry when it was added by mistake or the event was cancelled; otherwise past entries stay.

## Refreshing incomplete entries

Use this when the user asks to check for updates, fill in missing information, or confirm placeholder deadlines.

1. **Find the gaps:**
   ```bash
   ruby .claude/skills/update-deadlines/scripts/validate.rb --gaps
   ```
   It lists upcoming entries with a TBA deadline, TBD dates or place, a missing flag, or a "to be confirmed" note, plus each entry's link.
2. **Check each entry against its official source.** Start from the entry's link, then the venue's current CFP page or announcement. Search the web if the link is a generic homepage. Only official pages count: the conference site, the society's site, or the organisers' announcement. Third-party deadline aggregators are often stale or copied from this site, so they aren't a source.
3. **Change only what is confirmed.** Replace a placeholder value only when the official source states the new one. When everything for an entry is confirmed, remove the "Deadline to be confirmed ..." sentence from its note but keep the rest of the note. If only some fields are confirmed, update those and keep the placeholder wording for the others. If nothing is announced yet, leave the entry alone.
4. **Watch for side effects.** A confirmed location needs a matching `flag`. A confirmed mandatory abstract needs `abstract_deadline` and a note. If the official link for the edition changed (e.g. a new `2027.` subdomain), update `link` too.
5. **Validate** all touched ids with `validate.rb`, then run `--gaps` again to see what remains.
6. **Report** a table with one row per entry checked: the id, what changed (old → new), and the source link. List the entries that are still unconfirmed separately so the user knows what to check again later.

## Finding new editions of tracked venues

Use this when the user asks whether next year's editions are out (e.g. "is FAccT 2028 announced?", "check for new conferences we track").

1. **List the venues and what to look for:**
   ```bash
   ruby .claude/skills/update-deadlines/scripts/validate.rb --editions
   ```
   Venues are grouped by id stem, so all ICWSM rounds count as one venue. The output has three groups:
   - **due:** the latest tracked deadline has passed, so the next edition's call is the next thing authors need. Check these first.
   - **upcoming:** the latest tracked deadline is still ahead. The next edition is rarely announced yet, but check it if the user names it or asks for a full sweep.
   - **dormant:** not tracked for two or more years. The user may have stopped tracking these on purpose, so report them and ask before adding anything. When a series is renamed (EWAF became ECAF), add the old stem to the `aliases` map in the script so it isn't reported as dormant.
2. **Look for the official edition page.** Try the URL pattern of the latest edition first, such as `2027.naacl.org` → `2028.naacl.org` or `chi2027.acm.org` → `chi2028.acm.org`. Then check the series homepage and search the web. As in the refresh workflow, only official sites count. A page announcing the next host city and dates is enough to say the edition exists.
3. **Add an entry only when the edition is officially announced.** Copy the latest edition as a template, insert it at the top, and update every field from the official page.
   - If the dates and place are known but the deadline isn't, add it with a placeholder deadline. Base it on the previous edition shifted by one year, and say so in the note: `Deadline to be confirmed (placeholder based on last year''s schedule).` The `--gaps` refresh will pick it up later.
   - If only the year is mentioned, with no dates or place, don't add an entry. Report it instead.
   - Don't add an entry for an edition whose deadline has already passed unless the user wants a complete record.
4. **Validate** the new ids, then report one table: venue, what was found (new entry added, announced without dates, or nothing yet), and the source link.
