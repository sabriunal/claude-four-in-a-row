/* -*- Mode: vala; tab-width: 4; indent-tabs-mode: nil; c-basic-offset: 4 -*- */
/*
   This file is part of Four-in-a-row.

   Copyright © 2015, 2016, 2019 Arnaud Bonatti

   Four-in-a-row is free software: you can redistribute it and/or
   modify it under the terms of the GNU General Public License as published
   by the Free Software Foundation, either version 3 of the License, or
   (at your option) any later version.

   Four-in-a-row is distributed in the hope that it will be useful,
   but WITHOUT ANY WARRANTY; without even the implied warranty of
   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
   GNU General Public License for more details.

   You should have received a copy of the GNU General Public License along
   with Four-in-a-row.  If not, see <https://www.gnu.org/licenses/>.
*/

/* Draws the piece of the player whose turn it is, in the game menu button. */
private class PlayerIndicator : Object
{
    private unowned Gtk.DrawingArea area;
    private ThemeManager theme_manager;
    private Player player = Player.NOBODY;
    private Cairo.ImageSurface? tileset = null;
    private int tileset_size = 0;

    internal PlayerIndicator (Gtk.DrawingArea area, ThemeManager theme_manager)
    {
        this.area = area;
        this.theme_manager = theme_manager;
        area.set_draw_func (draw);
        theme_manager.theme_changed.connect (invalidate);
        area.notify ["scale-factor"].connect (invalidate);
    }

    internal void set_player (Player new_player)
    {
        player = new_player;
        area.queue_draw ();
    }

    private void invalidate ()
    {
        tileset = null;
        area.queue_draw ();
    }

    private void draw (Gtk.DrawingArea _area, Cairo.Context cr, int width, int height)
    {
        int size = int.min (width, height);
        if (size <= 0 || player == Player.NOBODY)
            return;
        if (tileset == null || tileset_size != size)
        {
            tileset = theme_manager.render_tileset (size, area.get_scale_factor ());
            tileset_size = size;
        }
        Tile tile = player == Player.HUMAN ? Tile.PLAYER1 : Tile.PLAYER2;
        ThemeManager.paint_tile (cr, (!) tileset, size, tile, (width - size) / 2, (height - size) / 2);
    }
}
