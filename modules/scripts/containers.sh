# The browser deletes the data of containers that are not in the list, so none is taken out. Without
# a list, those that were used are listed apart, together with the temporary ones. `nixium` has the
# ID of each container that was ever declared, because the data belongs to it
while IFS= read -r profile; do
  target="$dir/$profile/Preferences"
  jq -c --arg prefix "$prefix" --arg profile "$profile" --slurpfile declared "$containers" '
    .[$prefix].containers |= (
      .list //= [(.used // {})[] | select(.id | startswith("t-") | not)]
      | reduce ($declared[0][$profile] | to_entries[]) as { $key, $value } (.;
          (.nixium[$key]) as $known
          | [.nixium[]?] as $taken
          | (
              first(.list[] | select(.id == $known))
              // first(.list[] | select(.name == $value.name and (.id | IN($taken[]) | not)))
              // { id: "\($value.id)-\(now | floor)" }
              | .id
            ) as $id
          | .nixium[$key] = $id
          | (if any(.list[]; .id == $id) then . else .list += [{ $id }] end)
          | (.list[] | select(.id == $id)) |= . + $value + { $id }
        )
    )
  ' "$target" >"$target.nixium"
  mv "$target.nixium" "$target"
done < <(jq -r 'keys[]' "$containers")
