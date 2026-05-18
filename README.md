# ics-cleaner

A [Claude Code](https://claude.com/claude-code) skill that cleans up Canvas LMS `.ics` calendar feeds before importing into Google Calendar, Outlook, or another calendar app.

## What it does

Canvas calendar exports are noisy when imported straight into a work calendar:

- Every event is marked **Public** — coworkers see your event titles, not just "Busy."
- **All-day items** (assignment deadlines, due-date markers) block your whole day even though they aren't real commitments.
- The feed includes **every course** you're enrolled in, not just the ones you want visible.

This skill walks you through three fixes interactively:

1. **Drop courses** you don't want on your work calendar.
2. **Mark events Private** so coworkers see "Busy" with no titles or descriptions.
3. **Mark all-day items Free** so they don't visually block your day.

Then it writes the cleaned `.ics` to a path you choose. Import that file into a **new dedicated calendar** in your calendar app — both Google Calendar and Outlook let you create one — so you can wipe it cleanly later if you change your mind.

## Install

Requires [Claude Code](https://claude.com/claude-code).

```bash
git clone https://github.com/kcln/ics-cleaner ~/.claude/skills/ics-cleaner
```

That's it. The skill auto-registers next time you start a Claude Code session.

## Usage

In any Claude Code session, just say something like:

- *"clean up my Canvas calendar feed"*
- *"I want to import my Canvas ics into Outlook without coworkers seeing the titles"*
- *"fix my Canvas calendar before I import it"*

The skill walks you through:

1. The Canvas `.ics` URL (or local file path)
2. A preview of courses + event counts
3. Which courses to keep
4. Public vs Private
5. Busy vs Free for all-day items
6. Where to save the output file

## How it works

`scripts/preview.sh` parses the source and lists courses by their Canvas-embedded tag (the `[course_NNNNNN_NNNNNN]` bracket on every `SUMMARY` line).

`scripts/transform.sh` is a parameterized `awk` + `sed` pipeline that:

- Drops `VEVENT` blocks matching the drop-regex
- Optionally rewrites `CLASS:PUBLIC` → `CLASS:PRIVATE` on every kept event
- Optionally sets `TRANSP:TRANSPARENT` on events whose `DTSTART` contains `VALUE=DATE` (Canvas often duplicates this as `VALUE=DATE;VALUE=DATE`) or whose `DTSTART == DTEND` (zero-duration deadline markers)

Both scripts handle CRLF line endings and Canvas's parameter quirks.

## Tips

- **Subscribe to a URL instead** if you want auto-updates whenever Canvas changes events. This skill is a one-shot snapshot — you'd re-run it to pick up changes.
- **Import into a new calendar**, not your primary. There's no bulk "undo" for `.ics` imports — every event becomes a regular calendar entry that has to be deleted by hand. Importing into a dedicated calendar lets you wipe everything with one click.
- Skip this skill if you're fine with coworkers seeing your event titles, or your workplace runs open calendars where everyone sees everything anyway.

## License

MIT
