mkdir -p "$dir"
exec 9>"$dir/nixium.lock"
# The browser rewrites these files when it exits, so only the first instance may change them.
# This script holds the lock for as long as that instance runs
if ! flock -n 9; then
  exec "$browser" "$@" 9>&-
fi
if ! "$apply" 9>&-; then
  echo "nixium: could not apply the settings, starting without them" >&2
fi
"$browser" "$@" 9>&-
