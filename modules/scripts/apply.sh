umask 077
mkdir -p "$dir"
state="$dir/nixium.json" # the keys set last time, to remove those no longer declared
old='{}'
if [ -s "$state" ]; then old=$(<"$state"); fi

files=$(jq -r --argjson old "$old" '. + $old | keys[]' "$desired")
while IFS= read -r file; do
  target="$dir/$file"
  mkdir -p "$(dirname "$target")"
  if [ ! -s "$target" ]; then echo '{}' >"$target"; fi
  jq -c --arg file "$file" --argjson old "$old" --slurpfile desired "$desired" '
    ($desired[0][$file] // {}) as $new
    | reduce (($old[$file] // []) - ($new | keys))[] as $key (.; delpaths([$key | split(".")]))
    | reduce ($new | to_entries[]) as $entry (.; setpath($entry.key | split("."); $entry.value))
  ' "$target" >"$target.nixium"
  mv "$target.nixium" "$target"
done <<<"$files"

jq 'map_values(keys)' "$desired" >"$state.new"
mv "$state.new" "$state"
