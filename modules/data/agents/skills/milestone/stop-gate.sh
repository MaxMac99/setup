#!/usr/bin/env bash
# Stop hook of the milestone skill: a turn may not end while the session's
# concept document says `Status: building`. The skill registers the document
# in ~/concepts/.active/<session id>; without that file this hook does nothing.
# Only `- [ ] **<id>` steps inside the run's scope (`Until: M1.2 | phase 1 |
# all`) count; `[x]` is done and `[~]` waits for the user.
# Exit 2 blocks the stop and hands stderr back to Claude as the reason.
set -u

input=$(cat)
sid=$(printf '%s' "$input" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
[ -n "$sid" ] || exit 0

pointer="$HOME/concepts/.active/$sid"
[ -f "$pointer" ] || exit 0
doc=$(head -n 1 "$pointer")
[ -f "$doc" ] || exit 0

field() { sed -n "s/^\(- \)\{0,1\}$1:[[:space:]]*//p" "$doc" | head -n 1; }
[ "$(field Status)" = "building" ] || exit 0

until=$(field Until)
case "$until" in
  M[0-9]*.[0-9]*) prefix="${until#M}." ;;
  "phase "[0-9]*) prefix="${until#phase }." ;;
  *) prefix="" ;;
esac
pattern="^[[:space:]]*- \[ \] \*\*${prefix//./\\.}"

open=$(grep -c -E "$pattern" "$doc")
if [ "$open" -gt 0 ]; then
  next=$(grep -m 1 -E "$pattern" "$doc" | sed -E 's/^[[:space:]]*- \[ \] //')
  echo "$doc has $open open step(s) in scope '${until:-all}'. Continue with: $next" >&2
  echo "Blocked on the user? Set 'Status: waiting-user' and ask." >&2
else
  echo "No open step left in scope '${until:-all}' of $doc, but Status is still 'building'." >&2
  echo "Follow milestone section 4: pause and report, or ship." >&2
fi
exit 2
