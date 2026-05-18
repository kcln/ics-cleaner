---
name: ics-cleaner
description: Use when the user wants to clean up, filter, or transform a Canvas LMS .ics calendar feed before importing into Google Calendar, Outlook, or another calendar app. Trigger on phrases like "clean up my Canvas calendar," "fix my Canvas ics," "Canvas calendar for work calendar," "filter Canvas courses," "Canvas privacy," "hide Canvas details from coworkers," or any mention of importing a Canvas .ics with privacy, busy/free, or course-filtering concerns. Walks the user through dropping unwanted courses, marking events Private (CLASS), and marking all-day items Free (TRANSP), then writes the cleaned .ics to a path they choose. Even if the user does not explicitly say "skill," invoke this whenever a Canvas .ics URL or file is mentioned alongside calendar import.
---

# ICS Cleaner

Cleans a Canvas LMS calendar feed (.ics) for importing into a personal or work calendar.

**Why this exists:** Canvas exports are usually wrong for work-calendar use. Every event is `CLASS:PUBLIC` (coworkers see event titles instead of just "Busy"). All-day items (assignment markers) render as full-day blocks even though they're not real commitments. And the feed includes every course the user is enrolled in, not just the ones they want on their work calendar.

This skill walks the user through fixing all three.

## Flow

Run the steps below in order. Use `AskUserQuestion` for every user-facing choice except the URL and output path (those are free-form text — ask as plain prompts).

### Step 1 — Get the Canvas .ics source

Ask the user for the Canvas .ics URL **or** a local file path. Canvas URLs look like:

```
https://canvas.<institution>/feeds/calendars/user_<token>.ics
```

If they give a URL, `curl -fsSL` it to a temp file. If they give a local path, use it directly. Save the path as `$SRC` for the rest of the flow.

### Step 2 — Preview courses

Run `scripts/preview.sh "$SRC"` to get a tab-separated list of `course_tag<TAB>event_count<TAB>allday_count`. Format it for the user like:

```
Found N courses in the feed:
  - acct_201    42 events (10 all-day)
  - fin_310     38 events (12 all-day)
  - mgmt_405    27 events (8 all-day)
```

Course tags come from each event's `SUMMARY` line. Canvas formats summaries like:
`SUMMARY:<Course Name> <Event Name> [<course_tag>_<numeric_ids>]`. The tag is the lowercase prefix before the first numeric segment in the bracket.

### Step 3 — Pick courses to KEEP

Use `AskUserQuestion` with `multiSelect: true`. One option per course tag. Label each option with the human-readable course code if you can derive it from the SUMMARY line (e.g., "ACCT 201 (42 events)"); description should say "Drop or keep this course." Frame the question as "Which courses do you want to keep?" — default mental model is that selected = kept.

Build `drop_re` for the transform script by joining the **un-selected** tags with `|`. If the user keeps everything, `drop_re` is the empty string.

### Step 4 — CLASS choice (Public vs Private)

Use `AskUserQuestion` (single-select):

- **Question:** "Should events be marked Public or Private?"
- **Option 1 (Recommended, first):** "Private — coworkers see Busy only, no titles" → `make_private=1`
- **Option 2:** "Public — coworkers may see event titles (depends on calendar sharing settings)" → `make_private=0`

Default-recommend Private because the common case is "import to work calendar, hide details from coworkers."

### Step 5 — All-day TRANSP choice (Busy vs Free)

Use `AskUserQuestion` (single-select):

- **Question:** "All-day items (assignment markers, due dates) — show as Busy or Free?"
- **Option 1 (Recommended, first):** "Free — don't block my whole day" → `allday_free=1`
- **Option 2:** "Busy — block the day as if it's a real commitment" → `allday_free=0`

"All-day item" in this transform means an event whose DTSTART line contains `VALUE=DATE` in any form (Canvas often duplicates the parameter as `VALUE=DATE;VALUE=DATE`), OR an event where `DTSTART == DTEND` (zero-duration deadline marker — common Canvas pattern).

### Step 6 — Output path

Ask the user for the absolute path where the cleaned `.ics` should be written. Save as `$DST`.

**Derive the suggested default basename from the kept course tags** by running:

```bash
bash <skill-dir>/scripts/suggest_name.sh <kept_tag_1> <kept_tag_2> ...
```

Pass the kept tags exactly as they came out of `preview.sh` (lowercase, with underscores). The script uppercases each tag and strips underscores, concatenates them, and appends `canvasevents.ics`. So keeping `badm_567` + `mba_547` yields `BADM567MBA547canvasevents.ics`. The `(untagged)` pseudo-tag is ignored; if nothing remains, the script falls back to `canvas_cleaned.ics`.

For the directory portion of the default:
- If `$SRC` is a local file at `/path/to/foo.ics`, prefix the suggested basename with `/path/to/`.
- If `$SRC` is a remote URL (no meaningful local directory), prefix with `/Users/<user>/Desktop/` (or the user's home Desktop).

### Step 7 — Apply and report

Call the transform script:

```bash
bash <skill-dir>/scripts/transform.sh "$SRC" "$DST" "$drop_re" "$make_private" "$allday_free"
```

The script prints a summary to stderr. Surface that to the user along with:

- Final output path
- A short reminder: "Import into a NEW dedicated calendar in your calendar app — both Google Calendar and Outlook let you create one — so you can wipe it cleanly later. There's no bulk 'undo' for imported events."

## Implementation notes

- The skill is stateless. To change choices, re-run from Step 1 with the same URL.
- The transform script is the same awk pattern validated in real Canvas data: handles CRLF line endings, Canvas's doubled `VALUE=DATE;VALUE=DATE` form, and zero-duration deadlines.
- Don't try to be clever about dedup or merging — Canvas UIDs are stable, so re-imports overwrite cleanly.
- If the user asks "what should I do with this file?" after Step 7, point them at the dedicated-calendar pattern (import into a new calendar, not your primary, so you can delete the whole calendar to undo).
