# Leaves out of manuals and searches what another browser lists with the same text and type. It only
# marks these options, so that they work as before and editors still complete them
{ lib }:
let
  childrenOf = option: removeAttrs (option.type.getSubOptions option.loc) [ "_module" ];

  isListed =
    option:
    if lib.isOption option then
      option.visible or true != false
    else
      lib.any isListed (lib.attrValues option);

  isSame =
    a: b: a.description or null == b.description or null && a.type.description == b.type.description;

  hideIn =
    others:
    lib.mapAttrs (
      name: option:
      let
        other = others.${name};
        hidden = option // {
          visible = false;
        };
        children = hideIn (childrenOf other) (childrenOf option);
      in
      if !(others ? ${name}) || lib.isOption option != lib.isOption other then
        option
      else if !lib.isOption option then
        hideIn other option
      else if option.visible or true != true || childrenOf option == { } then
        if isSame option other then hidden else option
      else if isSame option other && !isListed children then
        hidden
      else
        option
        // {
          type = option.type // {
            getSubOptions = prefix: hideIn (other.type.getSubOptions prefix) (option.type.getSubOptions prefix);
          };
        }
    );

  hideRepeated =
    other: type:
    type
    // {
      getSubOptions = prefix: hideIn (other.getSubOptions prefix) (type.getSubOptions prefix);
      substSubModules = modules: hideRepeated other (type.substSubModules modules);
    };
in
hideRepeated
