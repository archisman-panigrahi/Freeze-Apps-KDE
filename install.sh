#!/bin/sh
# Install or update the widget and its icon for the current user.
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
plugin_id=com.github.archisman-panigrahi.freezetoggle
data_dir=${XDG_DATA_HOME:-"$HOME/.local/share"}
icon_dir="$data_dir/icons/hicolor/scalable/apps"

command -v kpackagetool6 >/dev/null 2>&1 || {
    echo "kpackagetool6 is required. Install this widget on KDE Plasma 6." >&2
    exit 1
}

install -d "$icon_dir"
install -m 644 "$project_dir/contents/images/$plugin_id.svg" "$icon_dir/$plugin_id.svg"

if command -v gtk-update-icon-cache >/dev/null 2>&1 && [ -f "$data_dir/icons/hicolor/index.theme" ]; then
    gtk-update-icon-cache -f -t "$data_dir/icons/hicolor" || true
fi

if kpackagetool6 --type Plasma/Applet --show "$plugin_id" >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --upgrade "$project_dir"
else
    kpackagetool6 --type Plasma/Applet --install "$project_dir"
fi
