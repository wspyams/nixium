{
  apply,
  coreutils,
  findutils,
  lib,
  linuxDir,
  package,
  program,
  runCommand,
  symlinkJoin,
  util-linux,
  writeShellApplication,
}:
let
  launcher = writeShellApplication {
    name = program;
    runtimeInputs = [
      coreutils
      findutils
      util-linux
    ];
    text = ''
      browser=${package}/bin/${program}
      apply=${lib.getExe apply}
      dir="''${XDG_CONFIG_HOME:-$HOME/.config}"/${linuxDir}
    ''
    + lib.readFile ../scripts/launcher.sh;
  };

  # Other names of the command and the desktop entries would go past the launcher
  replacements = runCommand "nixium-${program}-replacements" { } ''
    mkdir -p "$out"/bin "$out"/share/applications
    for command in ${package}/bin/*; do
      ln -s ${lib.getExe launcher} "$out/bin/$(basename "$command")"
    done
    for entry in ${package}/share/applications/*.desktop; do
      [ -e "$entry" ] || continue
      sed -E "s|^Exec=/nix/store/[^ ]*|Exec=${lib.getExe launcher}|" "$entry" \
        > "$out/share/applications/$(basename "$entry")"
    done
  '';
in
symlinkJoin {
  name = "nixium-${package.name}";
  # The first of two equal paths wins
  paths = [
    replacements
    package
  ];
  meta.mainProgram = program;
}
