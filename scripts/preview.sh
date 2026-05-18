#!/usr/bin/env bash
# Usage: preview.sh <input.ics>
# Prints a per-course summary: course tag, event count, all-day count.

set -euo pipefail
input="$1"

awk '
  BEGIN { RS="END:VEVENT"; ORS="" }
  NR > 1 {
    # extract course tag like "badm_567" from a SUMMARY line containing
    # "[badm_567_120265_260488]"
    match($0, /\[[a-z]+_[0-9]+_/)
    if (RSTART > 0) {
      tag = substr($0, RSTART+1, RLENGTH-2)
      counts[tag]++
      if ($0 ~ /VALUE=DATE/) allday[tag]++
    } else {
      counts["(untagged)"]++
    }
  }
  END {
    for (t in counts) printf "%s\t%d\t%d\n", t, counts[t], (t in allday ? allday[t] : 0)
  }
' "$input" | sort
