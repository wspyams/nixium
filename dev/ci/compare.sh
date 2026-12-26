directory=$(mktemp --directory)
trap 'rm -r "$directory"' EXIT
mkdir "$directory/repository"
git archive "$(git merge-base HEAD "$1")" | tar --extract --directory "$directory/repository"

evaluate() { # <part> <repository after the change> <option>...
  nix eval --impure "${@:3}" --expr \
    "(import $COMPARE { before = $directory/repository; after = $2; nixpkgs = $NIXPKGS; }).$1"
}
measure() { # <repository>
  NIX_SHOW_STATS=1 NIX_SHOW_STATS_PATH="$directory/statistics" evaluate sample "$1" --json >/dev/null
  cat "$directory/statistics"
}

evaluate report "$PWD" --raw
{
  measure "$directory/repository"
  measure "$PWD"
} | jq --raw-output --slurp '
  def change($name): map(getpath($name)) as [$before, $after]
    | "\($after / 1e5 | round / 10) million (\(($after / $before - 1) * 1000 | round / 10 | if . > 0 then "+\(.)" elif . == 0 then 0 else . end) %)";
  "**Evaluation of <code>dev/checks/systems/example.nix</code>**: thunks \(change(["nrThunks"])), bytes \(change(["gc", "totalBytes"]))"
'
