# Freeze certain apps to save battery

A KDE **Plasma 6** applet ("plasmoid", `org.example.freezetoggle`) that freezes/unfreezes
applications with **`SIGSTOP` / `SIGCONT`** to reduce battery use — e.g. read a PDF in
Okular while Firefox/Chromium/Chrome are paused in the background.

- **Freeze** → `pkill -A -STOP -u "$USER" -f '<pattern>'`
- **Unfreeze** → `pkill -A -CONT -u "$USER" -f '<pattern>'`

No background script; it calls `pkill` directly via KDE Plasma's `executable` QML engine
(which wraps commands in `sh -c`; `-A`, `pkill`'s `--ignore-ancestors`, prevents matching
its own wrapper shell).

`<pattern>` is built from the comma-separated list in **app settings**, as a POSIX-ERE
alternation. App names are regex-escaped. Shell `|` is safe because the pattern is quoted.

## Widget

- Name: **Freeze Certain Apps to save battery**; **title always shown** (`Plasmoid.title` + inner label).
- Buttons: **Freeze**, **Unfreeze** (no toggle).
- Compact default size (about `5 × 3` grid units, min `4 × 2`).

## App setting: apps to freeze

KConfigXT key `apps` (group `General`, `contents/config/main.xml`); **GUI editor in widget
settings**. `contents/config/config.qml` is a KDE Plasma `ConfigModel` adding a
**“Apps to freeze”** pane (`org.kde.plasma.configuration.ConfigCategory`,
`source: ConfigGeneral.qml`); `contents/config/ConfigGeneral.qml` is a
`Kirigami.FormLayout` with a `QQC2.TextField`, `property alias cfg_apps`.
`ConfigCategory.source: "ConfigGeneral.qml"`, page at `contents/ui/ConfigGeneral.qml`
(also mirrored at `contents/ui/config/ConfigGeneral.qml`).

- **Comma-separated** application names matched against full command line (`pkill -f`).
- **Default:** `firefox,chromium,chrome`
- Matching `firefox` also covers `firefox-bin`, `org.mozilla.firefox`, Flatpak, etc.;
  `chromium` covers `chromium-browser`; `chrome` covers `google-chrome`, `chrome-sandbox`, …

To configure: right-click widget → **Configure Freeze Certain Apps to save battery…** →
*Apps to freeze (comma-separated)*.

## Install (KDE Plasma 6)

```bash
kpackagetool6 --type Plasma/Applet --install .
# or upgrade an existing install:
kpackagetool6 --type Plasma/Applet --upgrade .
# restart shell:
kquitapp6 plasmashell; kstart plasmashell
```

Then right-click desktop → **Add Widgets…** → search **Freeze Certain Apps to save battery** → add.
Or place programmatically:

```bash
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
  'desktops()[0].addWidget("org.example.freezetoggle");'
```

Installed package goes to `~/.local/share/plasma/plasmoids/org.example.freezetoggle/`.

## Source layout

```
metadata.json                 KPackage metadata (KPackageStructure: Plasma/Applet)
contents/ui/main.qml          PlasmoidItem + Freeze/Unfreeze + pkill construction
contents/config/main.xml      KConfigXT schema; `apps` default `firefox,chromium,chrome`
contents/config/config.qml    Plasma `ConfigModel`; `ConfigCategory` “Apps to freeze”
contents/ui/ConfigGeneral.qml     Kirigami.FormLayout; `cfg_apps`; `QQC2.TextField`
contents/ui/config/ConfigGeneral.qml  mirror of `contents/ui/ConfigGeneral.qml`
```

## Semantics / safety

- `SIGSTOP` pauses CPU/network; `SIGCONT` resumes; no state is lost; notifications/sync
  pause while frozen. Use **Unfreeze** to restore, or `pkill -A -CONT -u "$USER" -f '<pattern>'`.
- Only processes owned by `$USER` are signaled. KDE executable engine uses `sh -c`; `-A`
  excludes ancestors; `pkill` excludes itself; applet id/paths do not contain app names.
- `pkill -f` uses POSIX ERE; app names are regex-escaped. This `pkill` is procps-ng 4.0.4.
