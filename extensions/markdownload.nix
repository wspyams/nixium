{
  name = "MarkDownload";
  ids = {
    chromium = "pcmpcfapbekmbjjkdalcgopdkipoggdi";
    firefox = "{1c5e4c6f-5530-49a3-b216-31ce7d744db0}";
  };
  defaults = "shared/default-options.js";
  object = "defaultOptions";
  storage = "sync";
  values = {
    bulletListMarker = [
      "*"
      "+"
      "-"
    ];
    codeBlockStyle = [
      "fenced"
      "indented"
    ];
    downloadMode = [
      "contentLink"
      "downloadsApi"
    ];
    emDelimiter = [
      "*"
      "_"
    ];
    fence = [
      "```"
      "~~~"
    ];
    headingStyle = [
      "atx"
      "setext"
    ];
    hr = [
      "***"
      "---"
      "___"
    ];
    imageRefStyle = [
      "inlined"
      "referenced"
    ];
    imageStyle = [
      "base64"
      "markdown"
      "noImage"
      "obsidian"
      "obsidian-nofolder"
      "originalSource"
    ];
    linkReferenceStyle = [
      "collapsed"
      "full"
      "shortcut"
    ];
    linkStyle = [
      "inlined"
      "referenced"
      "stripLinks"
    ];
    strongDelimiter = [
      "**"
      "__"
    ];
  };
  descriptions = {
    backmatter = "Text after the page, if `includeTemplate` is on.";
    disallowedChars = "Characters to leave out of file names.";
    downloadImages = "Whether to also download images.";
    frontmatter = "Text before the page, if `includeTemplate` is on.";
    imagePrefix = "Directory for images, with variables such as `{pageTitle}`.";
    includeTemplate = "Whether to add `frontmatter` and `backmatter`.";
    saveAs = "Whether to ask where to save.";
    title = "Name of the file, with variables such as `{pageTitle}`.";
    turndownEscape = "Whether to escape characters that Markdown would use.";
  };
}
