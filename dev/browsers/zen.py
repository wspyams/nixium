import json
import sys
import time
from pathlib import Path

from marionette import LIMIT, browser

first, changed, removed = sys.argv[1:]
NO_PAGES = ()  # Zen opens one in a small window without workspaces
profile = Path("zen").absolute()
failures = []


def compare(step, actual, expected):
    if actual != expected:
        failures.append(f"{step}:\n  {actual}\ninstead of\n  {expected}")


def run(call, script):
    """Runs JavaScript in the window, and gives what it returns"""
    call("Marionette:SetContext", value="chrome")
    script = f"""
      const done = arguments[arguments.length - 1];
      const {{ gBrowser, gZenWorkspaces, gZenMods, document }} = window;
      const {{ CustomKeys }} = ChromeUtils.importESModule(
        "moz-src:///browser/components/customkeys/CustomKeys.sys.mjs",
      );
      const spaceOf = (name) => gZenWorkspaces.getWorkspaces().find((space) => space.name === name);
      gZenWorkspaces.promiseInitialized
        .then(async () => {{ {script} }})
        .then((value) => done({{ value }}), (error) => done({{ error: `${{error}}` }}));
    """
    result = call("WebDriver:ExecuteAsyncScript", script=script)["value"]
    assert "error" not in result, result["error"]
    return result.get("value")


def keys(call, name):
    script = f"""
      const key = document.getElementById("{name}");
      return ["modifiers", "key", "keycode"].map((name) => key.getAttribute(name));
    """
    return run(call, script)


def wait_for_keys(call, expected):
    """The shortcuts are the last that nixium changes"""
    end = time.monotonic() + LIMIT
    while (actual := keys(call, "zen-compact-mode-toggle")) != expected:
        assert time.monotonic() < end, [*failures, f"the shortcut is {actual}"]
        time.sleep(0.05)
    check_errors(call)


def spaces(call):
    """The name, icon and tabs of each workspace"""
    script = """
      const addressOf = (tab) => {
        const { spec } = tab.linkedBrowser.currentURI;
        // One that is not loaded yet
        const { entries } = JSON.parse(SessionStore.getTabState(tab));
        return spec === "about:blank" ? (entries.at(-1)?.url ?? spec) : spec;
      };
      return gZenWorkspaces.getWorkspaces().map(({ uuid, name, icon }) => [
        name,
        icon ?? null,
        gZenWorkspaces.allStoredTabs
          .filter((tab) => tab.getAttribute("zen-workspace-id") === uuid)
          .filter((tab) => !tab.hasAttribute("zen-empty-tab"))
          .map((tab) => (tab.pinned ? "pinned " : "") + addressOf(tab)),
      ]);
    """
    return run(call, script)


def space(call, name):
    return run(call, f"return spaceOf('{name}')")


def outline(call):
    bar = "document.getElementById('nav-bar')"
    return run(call, f"return window.getComputedStyle({bar}).outlineWidth")


def store_mods(call):
    """What the mods from the store of Zen change"""
    script = """
      const styleOf = (id) => window.getComputedStyle(document.getElementById(id));
      const { fontSize } = styleOf("tabbrowser-tabs");
      return [
        window.getComputedStyle(gBrowser.selectedBrowser).clipPath !== "none",
        styleOf("nav-bar").fontFamily === "made-up",
        parseFloat(fontSize) / parseFloat(styleOf("nav-bar").fontSize),
      ];
    """
    return run(call, script)


def check_errors(call):
    script = """
      return Services.console.getMessageArray()
        .map(({ message }) => message)
        .filter((message) => message.includes("nixium: "));
    """
    compare("errors", run(call, script), [])


profile.mkdir()
(profile / "user.js").write_text(
    'user_pref("marionette.port", 0);\nuser_pref("browser.startup.page", 3);\n'
)

with browser(first, profile, NO_PAGES) as call:
    wait_for_keys(call, ["accel,alt", "Y", None])
    compare("off", keys(call, "zen-copy-url"), [None, None, None])
    names = [[name, icon] for name, icon, _ in spaces(call)]
    compare("new", names, [["mail", None], ["Work", "💼"], ["Space", None], ["closed", None], ["tabs", None]])
    work, tabs = space(call, "Work"), space(call, "tabs")
    container = run(
        call,
        """
        const { ContextualIdentityService } = ChromeUtils.importESModule(
          "moz-src:///toolkit/components/contextualidentity/ContextualIdentityService.sys.mjs",
        );
        return ContextualIdentityService.getUserContextLabel(spaceOf("Work").containerTabId);
        """,
    )
    compare("container", container, "Work")
    compare("color", work["theme"]["gradientColors"][0]["c"], [255, 128, 0])
    compare("mod", outline(call), "7px")

    run(
        call,
        """
        const open = (path, name) => {
          const tab = gBrowser.addTrustedTab("data:text/html," + path);
          gZenWorkspaces.moveTabToWorkspace(tab, spaceOf(name).uuid);
          return tab;
        };
        open("job", "Work");
        gBrowser.pinTab(open("pinned", "Work"));
        open("tab", "tabs");
        open("closed", "closed");
        await gZenWorkspaces.createAndSaveWorkspace("Mine", undefined, true);
        open("mine", "Mine");
        gZenWorkspaces.saveWorkspace({ ...spaceOf("Work"), name: "Renamed", icon: "🐟" });
        CustomKeys.changeKey("zen-compact-mode-toggle", { modifiers: "accel", key: "J" });
        CustomKeys.changeKey("key_savePage", { modifiers: "accel,alt", key: "K" });
        """,
    )
    end = time.monotonic() + LIMIT
    while "about:blank" in str(spaces(call)):
        assert time.monotonic() < end, "a tab does not load"
        time.sleep(0.05)
    closed = space(call, "closed")["uuid"]
    find = f"(tab) => tab.getAttribute('zen-workspace-id') === '{closed}'"
    run(call, f"gBrowser.removeTab(gZenWorkspaces.allStoredTabs.find({find}))")

# One that is not from nixium
folder = profile / "chrome/zen-themes/own"
folder.mkdir(parents=True)
(folder / "chrome.css").write_text("#nav-bar { outline-offset: 5px !important; } /* żółć */")
listed = profile / "zen-themes.json"
own = {"id": "own", "name": "Own", "version": "2.0.0", "enabled": True}
listed.write_text(json.dumps(json.loads(listed.read_text()) | {"own": own}))

tabs_of_work = ["pinned data:text/html,pinned", "data:text/html,job"]
expected = [
    ["mail", None, []],
    ["Work", "💼", tabs_of_work],
    ["Space", None, []],
    ["closed", None, []],
    ["tabs", None, ["data:text/html,tab"]],
    ["Mine", None, ["data:text/html,mine"]],
]
with browser(first, profile, NO_PAGES) as call:
    wait_for_keys(call, ["accel,alt", "Y", None])
    compare("again", spaces(call), expected)
    compare("same IDs", [space(call, "Work"), space(call, "tabs")], [work, tabs])
    compare("mod again", outline(call), "7px")
    compare("mods of the store", store_mods(call), [True, True, 1.3])

with browser(changed, profile, NO_PAGES) as call:
    wait_for_keys(call, [None, None, "VK_F8"])
    compare("no longer off", keys(call, "zen-copy-url"), ["accel,shift", "C", None])
    expected = [
        # Its icon is not declared anymore. `mail` was empty
        ["Job", "🐟", tabs_of_work],
        ["Space", None, []],
        ["closed", None, []],  # The tab can be opened again
        ["tabs", None, ["data:text/html,tab"]],
        ["Mine", "🏠", ["data:text/html,mine"]],
    ]
    compare("changed", spaces(call), expected)
    compare("same ID", space(call, "Job")["uuid"], work["uuid"])
    compare("no color", space(call, "Job")["theme"]["gradientColors"], [])
    compare("mod with its default", outline(call), "6px")
    compare("no mods of the store", store_mods(call), [False, False, 1])

with browser(removed, profile, NO_PAGES) as call:
    wait_for_keys(call, ["accel", "J", None])
    compare("removed", spaces(call), expected)
    compare("shortcut of the user", keys(call, "key_savePage"), ["accel,alt", "K", None])
    compare("no mod", outline(call), "3px")  # what it is without a style
    compare("mods", run(call, "return gZenMods.getMods()"), {"own": own})
    style = (profile / "chrome/zen-themes.css").read_text()
    compare("style of the other mod", "żółć" in style and "test-width" not in style, True)
    compare("folders", [path.name for path in folder.parent.iterdir()], ["own"])

if failures:
    sys.exit("\n".join(failures))
