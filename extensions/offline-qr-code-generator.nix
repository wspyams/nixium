{
  name = "Offline QR Code Generator";
  ids.firefox = "offline-qr-code@rugk.github.io";
  defaults = "common/modules/data/DefaultSettings.js";
  object = "defaultSettings";
  storage = "sync";
  omit = [
    "debugMode"
    "randomTips"
  ];
  values = {
    "qrCodeSize.sizeType" = [
      "auto"
      "fixed"
      "remember"
    ];
    qrErrorCorrection = [
      "H"
      "L"
      "M"
      "Q"
    ];
  };
  descriptions = {
    autoGetSelectedText = "Whether to start with the selected text.";
    monospaceFont = "Whether the text field has a font with fixed widths.";
    popupIconColored = "Whether the toolbar icon has colors.";
    qrBackgroundColor = "Color of the background.";
    qrCodeSize = "Size of the code.";
    "qrCodeSize.size" = "Size in pixels.";
    qrColor = "Color of the code.";
    qrErrorCorrection = "How much of the code can be damaged, from `L` to `H`.";
    qrQuietZone = "Width of the border.";
  };
}
