{
  name = "Cookie Quick Manager";
  ids.firefox = "{60f82f00-9ad5-4de5-b31c-b16a47c51558}";
  defaults = "options.js";
  object = "storage.local.get";
  storage = "local";
  values = {
    skin = [
      "default"
      "hacker_style"
    ];
    template = [
      "JSON"
      "NETSCAPE"
    ];
  };
  descriptions = {
    delete_all_on_restart = "Whether to delete cookies that are not protected when the browser starts.";
    display_deletion_alert = "Whether to ask before deleting.";
    import_protected_cookies = "Whether imported cookies are protected.";
    open_in_new_tab = "Whether to open in a tab.";
    prevent_protected_cookies_deletion = "Whether sites cannot delete protected cookies.";
    skin = "Colors.";
    template = "Format of exported cookies.";
  };
}
