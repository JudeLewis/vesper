#!/bin/zsh
# One version's Mac changes from CHANGELOG.md, as simple HTML, for the "what's new" that
# automatic updates show (SPEC.md 10.1). Used by release.sh.
#   ./scripts/release-notes.sh 0.2
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="$1"
# Escape the HTML characters, keep only the words of links, and drop ` and *. Then, under
# "## <version> ", keep the lines before any "### " heading and those under "### Mac" (not
# iPhone or Project), as paragraphs and a list. awk reads to the end rather than stopping
# early, so sed is never cut off mid-write.
sed -E -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/\[([^]]*)\]\([^)]*\)/\1/g' -e 's/[`*]//g' CHANGELOG.md \
  | awk -v v="$VERSION" '
      /^## / { if (f) { f = 0; done = 1 } else if (!done && $2 == v) { f = 1; part = "" }; next }
      !f { next }
      /^### / { part = substr($0, 5); next }
      part != "" && part != "Mac" { next }
      /^- / { if (!l) { print "<ul>"; l = 1 }; print "<li>" substr($0, 3) "</li>"; next }
      /^[[:space:]]*$/ { next }
      { if (l) { print "</ul>"; l = 0 }; print "<p>" $0 "</p>" }
      END { if (l) print "</ul>" }'
