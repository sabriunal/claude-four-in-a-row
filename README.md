# Four-in-a-row (GTK 4)

**WARNING: Do not publish!**

> This is a 100% (Claude Code) port of GNOME Four-in-a-row. Not intended to be published on any software store. 

![Screenshot](https://raw.githubusercontent.com/sabriunal/claude-four-in-a-row/95126ff89c7d39f700dffb3162b44bd29726cb46/data/screenshot.png)

---

An unofficial GTK 4 and libadwaita port of GNOME Four-in-a-row, the classic
game where two players drop marbles in a grid and try to make a line of four.

Application ID: `io.github.sabriunal.claude-four-in-a-row`

This port is not affiliated with the GNOME project and is maintained
separately from the upstream repository.

## Building

With Flatpak:

    flatpak run org.flatpak.Builder --user --install --force-clean build-dir io.github.sabriunal.claude-four-in-a-row.yaml
    flatpak run io.github.sabriunal.claude-four-in-a-row

With Meson (requires GTK ≥ 4.18, libadwaita ≥ 1.8, librsvg and Vala):

    meson setup _build
    meson compile -C _build
    meson test -C _build

## Credits

Based on GNOME Four-in-a-row by Tim Musson, David Neary, Nikhar Agrawal,
Jacob Humphrey, Arnaud Bonatti and many contributors and translators.
Licensed under the GNU General Public License, version 3 or later.
