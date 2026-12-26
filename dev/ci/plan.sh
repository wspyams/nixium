# Prints what the jobs of `.github/workflows/check.yml` have to do for the changes since the commit
# `$1`, as lines for `$GITHUB_OUTPUT`. A test whose derivation did not change has the same result, so
# it is left out. Without a commit, with `$2`, or if the commit cannot be evaluated, it is everything
directory=$(mktemp --directory)
trap 'rm -r "$directory"' EXIT

evaluate() { # <name> <commit>
  local system
  local repository="git+file://$PWD?${2:+rev=$2&}dir"
  # One after another, because the CI has not enough memory for more
  for system in x86_64-linux aarch64-linux aarch64-darwin; do
    nix eval --json "$repository=dev#jobs.$system" >"$directory/$1-jobs-$system" || return
  done
  nix eval --json "$repository=.#packages.x86_64-linux" \
    --apply 'builtins.mapAttrs (_: tool: tool.drvPath)' >"$directory/$1-tools"
}
changed() { # <path>...
  [ -n "$everything" ] || ! git diff --quiet "$base" -- "$@"
}
tool_changed() {
  jq --exit-status --null-input --arg tool "$1" 'input[$tool] != input[$tool]' \
    "$directory/base-tools" "$directory/head-tools" >/dev/null
}

everything=
evaluate head ""
if ! base=$(git merge-base HEAD "${1:-}") ||
  [ -n "${2:-}" ] || changed .github/workflows/check.yml dev/ci/plan.sh dev/flake.nix || ! evaluate base "$base"; then
  everything=true
  rm -f "$directory"/base-*
  echo '{}' | tee "$directory/base-jobs" >"$directory/base-tools"
fi

# These jobs also read the servers of others, which no derivation tells
data=false
if changed data/browsers data/policies data/tracked.json || tool_changed generate; then
  data=true
fi
definitions=()
if tool_changed extension; then
  definitions=(extensions/*.nix)
elif changed extensions; then
  while read -r name; do
    if [ -e "$name.nix" ]; then definitions+=("$name.nix"); fi
  done < <(git diff --name-only "$base" -- extensions | sed 's/\.[a-z]*$//' | sort --unique)
fi

echo "base=$base"
echo "data=$data"
echo "definitions=${definitions[*]}"
jq --raw-output --null-input \
  --slurpfile base <(cat "$directory"/base-jobs*) \
  --slurpfile head <(cat "$directory"/head-jobs*) '
  ($base | add) as $base
  | $head | add | to_entries | map(
    .key as $name
    | .value.runner as $runner
    | .value.tests
    | to_entries
    | map(select(.value != $base[$name].tests[.key]) | "./dev#" + .key)
    # More than these would take too long in one job
    | range(0; length; 15) as $start
    | {
        name: ($name + if length > 15 then " \($start / 15 + 1)" else "" end),
        $runner,
        tests: .[$start:$start + 15] | join(" ")
      }
  )
  | "tests=\(tojson)"
'
