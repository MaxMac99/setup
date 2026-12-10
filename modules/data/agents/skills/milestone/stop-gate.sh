#!/usr/bin/env bash
# Stop hook of the milestone skill: a turn may not end while the session's
# concept document says `Status: building`. The skill registers the document
# in ~/concepts/.active/<session id>; without that file this hook does nothing.
# Exit 2 blocks the stop and hands stderr back to Claude as the reason.
set -u

input=$(cat)
sid=$(printf '%s' "$input" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
[ -n "$sid" ] || exit 0

pointer="$HOME/concepts/.active/$sid"
[ -f "$pointer" ] || exit 0
doc=$(head -n 1 "$pointer")
[ -f "$doc" ] || exit 0

status=$(sed -n 's/^Status:[[:space:]]*//p' "$doc" | head -n 1)
[ "$status" = "building" ] || exit 0

open=$(grep -c -E '^[[:space:]]*- \[ \] ' "$doc")
if [ "$open" -gt 0 ]; then
  next=$(grep -m 1 -E '^[[:space:]]*- \[ \] ' "$doc" | sed -E 's/^[[:space:]]*- \[ \] //')
  echo "$doc has $open open step(s). Continue with: $next" >&2
  echo "Blocked on the user? Set 'Status: waiting-user' and ask." >&2
else
  echo "Every step in $doc is ticked, but Status is still 'building'." >&2
  echo "Continue with review, harvest, pull request and CI (milestone sections 3-4)." >&2
fi
exit 2
