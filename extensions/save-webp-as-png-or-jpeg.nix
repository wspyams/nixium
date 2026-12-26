{
  name = "Save webP as PNG or JPEG";
  ids.firefox = "savewebpas@jeffersonscher.com";
  defaults = "options.js";
  object = "oSettings";
  storage = "local";
  path = [ "prefs" ];
  omit = [
    "btnsaveasie"
    "btnstalwebp"
    "btnstandalone"
    "expandinfo"
    "keepprivate"
    "nameimg"
    "noperm"
    "nopermkeepopen"
    "subfolder"
    "usefolder"
  ];
  values = {
    menuctrl = [
      "copy2clip"
      "requestAsIE"
      "savejpg100"
      "savejpg75"
      "savejpg80"
      "savejpg85"
      "savejpg92"
      "savepng"
      "showbar"
    ];
    menuplain = [
      "copy2clip"
      "requestAsIE"
      "savejpg100"
      "savejpg75"
      "savejpg80"
      "savejpg85"
      "savejpg92"
      "savepng"
      "showbar"
    ];
    menushift = [
      "copy2clip"
      "requestAsIE"
      "savejpg100"
      "savejpg75"
      "savejpg80"
      "savejpg85"
      "savejpg92"
      "savepng"
      "showbar"
    ];
  };
  descriptions = {
    btnautoclose = "Whether the buttons close after saving.";
    menuctrl = "What the entry of the context menu does with Ctrl.";
    menuplain = "What the entry of the context menu does.";
    menushift = "What the entry of the context menu does with Shift.";
  };
}
