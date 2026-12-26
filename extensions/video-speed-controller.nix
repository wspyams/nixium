{
  name = "Video Speed Controller";
  ids = {
    chromium = "nffaoalbilbmmfgbnbgppjihopabppdk";
    firefox = "{7be2ba16-0f1e-4d93-9ebc-5164397477a9}";
  };
  defaults = "options.js";
  object = "tcDefaults";
  storage = "sync";
  omit = [
    "displayKeyCode"
    "keyBindings"
    # Nothing reads this
    "speed"
  ];
  descriptions = {
    audioBoolean = "Whether to also control audio.";
    controllerOpacity = "Opacity of the controls, from 0 to 1.";
    enabled = "Whether to control anything.";
    forceLastSavedSpeed = "Whether to go back to your speed when a site changes it.";
    rememberSpeed = "Whether to use the last speed for new videos.";
    startHidden = "Whether the controls are hidden at first.";
  };
}
