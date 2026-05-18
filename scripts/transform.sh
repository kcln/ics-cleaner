#!/usr/bin/env bash
# Usage:
#   transform.sh <input.ics> <output.ics> <drop_regex> <make_private:0|1> <allday_free:0|1>
#
# Args:
#   drop_regex   Regex matching course tags to DROP (e.g. "accy_503|psyc_400").
#                Pass empty string "" to drop nothing.
#   make_private 1 = rewrite every CLASS:PUBLIC -> CLASS:PRIVATE
#   allday_free  1 = set TRANSP:TRANSPARENT on all-day events and zero-duration
#                    deadline markers (so they show as Free, not Busy).
#
# Canvas quirks handled:
#   - All-day events come as `DTSTART;VALUE=DATE;VALUE=DATE:` (param doubled)
#   - Many deadline events have DTSTART == DTEND (zero duration)
#   - File is CRLF; we preserve line endings on insertion.

set -euo pipefail

if [ "$#" -ne 5 ]; then
  echo "Usage: $0 <input.ics> <output.ics> <drop_regex> <make_private:0|1> <allday_free:0|1>" >&2
  exit 2
fi

input="$1"; output="$2"; drop_re="$3"; make_private="$4"; allday_free="$5"

awk -v drop_re="$drop_re" -v allday_free="$allday_free" '
  BEGIN { in_event=0; buf=""; dtstart=""; dtend=""; allday=0 }
  /^BEGIN:VEVENT/ { in_event=1; buf=$0 ORS; dtstart=""; dtend=""; allday=0; next }
  in_event && /^DTSTART/ {
    if ($0 ~ /VALUE=DATE/) allday=1
    p = index($0, ":"); if (p>0) { v=substr($0,p+1); sub(/\r$/,"",v); dtstart=v }
    buf = buf $0 ORS; next
  }
  in_event && /^DTEND/ {
    p = index($0, ":"); if (p>0) { v=substr($0,p+1); sub(/\r$/,"",v); dtend=v }
    buf = buf $0 ORS; next
  }
  in_event && /^END:VEVENT/ {
    buf = buf $0 ORS
    if (drop_re != "" && buf ~ drop_re) { in_event=0; buf=""; next }
    zero_dur = (dtstart != "" && dtstart == dtend)
    if (allday_free == "1" && (allday || zero_dur)) {
      if (buf ~ /TRANSP:OPAQUE/) gsub(/TRANSP:OPAQUE/, "TRANSP:TRANSPARENT", buf)
      else if (buf !~ /TRANSP:/) sub(/END:VEVENT/, "TRANSP:TRANSPARENT\r\nEND:VEVENT", buf)
    }
    printf "%s", buf
    in_event=0; buf=""; next
  }
  in_event { buf = buf $0 ORS; next }
  { print }
' "$input" | \
  if [ "$make_private" = "1" ]; then sed 's/CLASS:PUBLIC/CLASS:PRIVATE/g'; else cat; fi \
  > "$output"

# Summary to stderr so the caller can show the user
total=$(grep -c '^BEGIN:VEVENT' "$output" || true)
priv=$(grep -c '^CLASS:PRIVATE' "$output" || true)
free=$(grep -c '^TRANSP:TRANSPARENT' "$output" || true)
echo "Wrote: $output" >&2
echo "  Events kept    : $total" >&2
echo "  CLASS:PRIVATE  : $priv" >&2
echo "  TRANSP:TRANSP. : $free" >&2
