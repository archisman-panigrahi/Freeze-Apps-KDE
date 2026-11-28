#!/bin/sh
# Remove the widget and its icon for the current user.
set -eu

plugin_id=com.github.archisman-panigrahi.freezetoggle
data_dir=${XDG_DATA_HOME:-"$HOME/.local/share"}
package_root="$data_dir/plasma/plasmoids"
icon_dir="$data_dir/icons/hicolor/scalable/apps"

if [ -d "$package_root/$plugin_id" ]; then
    command -v kpackagetool6 >/dev/null 2>&1 || {
        echo "kpackagetool6 is required to uninstall this widget." >&2
        exit 1
    }
    kpackagetool6 --type Plasma/Applet --packageroot "$package_root" --remove "$plugin_id"
fi

rm -f "$icon_dir/$plugin_id.svg"

if command -v gtk-update-icon-cache >/dev/null 2>&1 && [ -f "$data_dir/icons/hicolor/index.theme" ]; then
    gtk-update-icon-cache -f -t "$data_dir/icons/hicolor" || true
fi

echo "Removed Freeze certain apps to save battery and its icon."
