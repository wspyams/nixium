managed="/Library/Managed Preferences"
record="/Library/Application Support/nixium/policies" # the files written last time
mkdir -p "$managed" "$(dirname "$record")"
if [ -f "$record" ]; then
  while IFS= read -r file; do
    rm -f "${managed:?}/${file:?}"
  done <"$record"
fi
: >"$record"
for file in "$policies"/*.plist; do
  [ -e "$file" ] || continue
  install -m 644 "$file" "$managed/$(basename "$file")"
  basename "$file" >>"$record"
done
killall cfprefsd 2>/dev/null || true
