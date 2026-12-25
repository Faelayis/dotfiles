//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray
// Lucid-styled custom screen-share picker for xdg-desktop-portal-hyprland.
import QtQuick
import Quickshell
import qs.lucidshare

ShellRoot {
    settings.watchFiles: false

    SharePicker {
    }
}
