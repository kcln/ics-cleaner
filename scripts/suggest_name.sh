#!/usr/bin/env bash
# Usage: suggest_name.sh <kept_tag> [<kept_tag> ...]
# Prints a suggested default basename for the cleaned .ics, derived from the
# kept course tags. Each tag like "badm_567" becomes "BADM567"; the
# "(untagged)" pseudo-tag is ignored. Tags are concatenated in the order given.
#
# Examples:
#   suggest_name.sh badm_567 mba_547      -> BADM567MBA547canvasevents.ics
#   suggest_name.sh mba_547               -> MBA547canvasevents.ics
#   suggest_name.sh badm_567 "(untagged)" -> BADM567canvasevents.ics
#   suggest_name.sh "(untagged)"          -> canvas_cleaned.ics
#   suggest_name.sh                       -> canvas_cleaned.ics

set -euo pipefail

acc=""
for tag in "$@"; do
  [ "$tag" = "(untagged)" ] && continue
  [ -z "$tag" ] && continue
  # uppercase + strip underscores (portable across bash 3.2 on macOS)
  clean=$(printf "%s" "$tag" | tr -d '_' | tr '[:lower:]' '[:upper:]')
  acc="${acc}${clean}"
done

if [ -z "$acc" ]; then
  printf "canvas_cleaned.ics\n"
else
  printf "%scanvasevents.ics\n" "$acc"
fi
