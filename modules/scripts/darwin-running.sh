# The link names the host and process of a running instance, which would overwrite the files
if lock=$(readlink "$dir/SingletonLock") && kill -0 "${lock##*-}" 2>/dev/null; then
  echo "nixium: quit the browser and activate again to apply the settings in $dir" >&2
  exit 0
fi
