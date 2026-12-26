umask 077
mkdir -p "$dir/External Extensions"
# Home Manager and hjem have files with other names there, for Chromium
file="$dir/External Extensions/external_extensions.json"
state="$dir/nixium-extensions.json" # the IDs that are from here
ours='[]'
if [ -s "$state" ]; then ours=$(jq -ce arrays "$state") || ours='[]'; fi
known=(--argjson declared "$declared" --argjson ours "$ours" --slurpfile packages "$packages")

# The browser deletes an extension and its data when nothing declares it the way it was installed:
# with a file (2), or by a policy or file of Chromium, which has the same profiles (6, and 7 when
# forced). It never does that to those that the user installed (1), and policies can take them over
for preferences in "$dir"/*/Preferences; do
  [ -s "$preferences" ] || continue
  if jq -c "${known[@]}" --argjson pinned "$pinned" '
    def move($ids; $from; $to):
      reduce $ids[] as $id (.;
        if .extensions.settings[$id].location | IN($from[]) then .extensions.settings[$id].location = $to end);
    move($declared; [2, 6, 7]; 1)
    | move($ours - $declared; [1, 2]; 6)
    | (.extensions.pinned_extensions // []) as $own
    | if $pinned - $own == [] then . else .extensions.pinned_extensions = $own + ($pinned - $own) end
  ' "$preferences" >"$preferences.nixium"; then
    mv "$preferences.nixium" "$preferences"
  else
    rm -f "$preferences.nixium"
    echo "nixium: could not change $preferences" >&2
  fi
done

if [ ! -s "$file" ]; then echo '{}' >"$file"; fi
# In case this is killed, the next run has to know all of them
jq -nc "${known[@]}" '$ours + ($packages[0] | keys) | unique' >"$state.new"
mv "$state.new" "$state"
if jq -c "${known[@]}" 'delpaths($ours - $declared | map([.])) + $packages[0]' "$file" >"$file.nixium"; then
  mv "$file.nixium" "$file"
  jq -nc "${known[@]}" '$ours - ($ours - $declared) + ($packages[0] | keys) | unique' >"$state.new"
  mv "$state.new" "$state"
else
  rm -f "$file.nixium"
  echo "nixium: could not change $file" >&2
fi
