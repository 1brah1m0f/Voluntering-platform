#!/usr/bin/env bash
# Writes the .env the app is built with: the database address and the public key that the site
# itself sends to every visitor. Stops if the key is anything but the public one.
# Usage: tool/site_env.sh <file>
set -euo pipefail
site=https://www.openlyapply.com
out=$1
code=$(mktemp)
for file in $(curl -fsSL --retry 3 "$site/" | grep -oE '/assets/[A-Za-z0-9_.-]+\.js' | sort -u); do
  curl -fsSL --retry 3 "$site$file" >> "$code"
done

one() { # what, pattern
  local found
  found=$(grep -oE "$2" "$code" | sort -u || true)
  [ "$(printf '%s\n' "$found" | grep -c .)" = 1 ] || { echo "::error::$1 was not found on the site" >&2; exit 1; }
  printf '%s' "$found"
}
url=$(one 'The database address' 'https://[a-z0-9]{20}\.supabase\.co')
key=$(one 'The public key' 'sb_publishable_[A-Za-z0-9_-]+|eyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+')
rm "$code"

if [[ $key == eyJ* ]]; then
  role=$(printf '%s' "$key" | python3 -c '
import base64, json, sys
body = sys.stdin.read().split(".")[1]
print(json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4))).get("role"))')
  [ "$role" = anon ] || { echo '::error::The key on the site is not the public one' >&2; exit 1; }
fi
printf 'VITE_SUPABASE_URL=%s\nVITE_SUPABASE_ANON_KEY=%s\nGOOGLE_SIGN_IN=%s\n' "$url" "$key" "${GOOGLE_SIGN_IN:-false}" > "$out"
echo "Written: $out"
