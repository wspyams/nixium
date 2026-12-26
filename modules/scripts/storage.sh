state="$dir/nixium-storage.json" # the databases with something from here
if [ ! -e "$state" ]; then echo '{}' >"$state"; fi
if ! jq --exit-status 'type == "object" and all(.[]; type == "object" or . == true)' "$state" >/dev/null; then
  echo "nixium: $state is damaged, so settings that are no longer declared stay" >&2
  echo '{}' >"$state"
fi

# The tools note next to the data what is from here. Before they did, it was in this file.
# All of it goes through files and pipes, because the size of an argument is limited
changes=$(jq -r --slurpfile previous "$state" '
  . as $declared
  | (. + $previous[0] | keys[]) as $database
  | $database, ({
      previous: ($previous[0][$database] | objects // {}),
      declared: ($declared[$database] // {})
    } | tojson)
' "$storage")
# In case this is killed, the next run has to look at all databases that this one can change
jq --slurpfile declared "$storage" '($declared[0] | map_values({})) * .' "$state" >"$state.new"
mv "$state.new" "$state"
applied=()
while IFS= read -r database && IFS= read -r change; do
  if nixium-storage "$dir/$database" "$dir/nixium-backup/$database" <<<"$change"; then
    applied+=("$database")
  fi
done <<<"$changes"

jq --slurpfile declared "$storage" '
  reduce $ARGS.positional[] as $database (.; .[$database] = ($declared[0] | has($database) and .[$database] != {}))
  | map_values(select(. != false and . != {}))
' "$state" --args "${applied[@]}" >"$state.new"
mv "$state.new" "$state"
