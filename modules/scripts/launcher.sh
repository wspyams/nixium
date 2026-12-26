mkdir -p "$dir"
# While the settings are applied, no other instance may start: Chromium deletes a database that it
# finds locked for more than a second. `apply` inherits this lock, so it outlives a launcher that
# was killed
applying=$dir/nixium-apply.lock
# The browser rewrites these files when it exits, so only the first instance may change them.
# This script holds the lock for as long as that instance runs. One that restarted itself runs on
# without it, but listens on its socket
running() {
  local socket
  socket=$(readlink "$dir/SingletonSocket") && [[ $(</proc/net/unix)$'\n' == *" $socket"$'\n'* ]]
}
# Without locks, the browser starts without the settings
if ! exec 8>"$applying" || ! flock --timeout 90 8 ||
  ! exec 9>"$dir/nixium.lock" || ! flock --nonblock 9 || running; then
  exec "$browser" "$@" 8>&- 9>&-
fi
# A run that was killed leaves a copy of the data there, also of what is no longer declared
leftovers() {
  [ ! -d "$dir/nixium-backup" ] || find "$dir/nixium-backup" -mindepth 2 \
    \( -name '*.new' -o -name '*.new.backup' -o -name '*.original' \) -prune "$@"
}
if [ -n "$(leftovers -print -quit)" ]; then
  # What replaced it has to be on the disk first
  sync --file-system "$dir" && leftovers -exec rm --recursive {} + || true
fi
# It can be killed at any time. After that, a browser without the settings is better than none
if ! timeout --kill-after=5 60 "$apply" 9>&-; then
  echo "nixium: could not apply the settings, starting without them" >&2
fi
# What `apply` started can outlive it
if exec 8>"$applying"; then flock --timeout 10 8 || true; fi
exec 8>&-
"$browser" "$@" 9>&-
