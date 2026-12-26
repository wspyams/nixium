# What was chosen in the browser goes before a recommended policy
for preferences in "$dir"/*/Preferences; do
  [ -s "$preferences" ] || continue
  jq -c 'del(.default_search_provider_data)' "$preferences" >"$preferences.nixium"
  mv "$preferences.nixium" "$preferences"
done
