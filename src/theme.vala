/* -*- Mode: vala; tab-width: 4; indent-tabs-mode: nil; c-basic-offset: 4 -*- */
/*
   This file is part of Four-in-a-row.

   Copyright © 2018 Jacob Humphrey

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

/* Positions of the tiles in a tileset image, from left to right. */
private enum Tile {
    PLAYER1,
    PLAYER2,
    CLEAR,
    CLEAR_CURSOR,
    PLAYER1_CURSOR,
    PLAYER2_CURSOR;

    internal const int COUNT = 6;
}

private class ThemeManager : Object
{
    internal signal void theme_changed ();

    private int _theme_id = -1;
    public int theme_id
    {
        get { return _theme_id; }
        set
        {
            int new_id = value.clamp (0, theme.length - 1);
            if (new_id == _theme_id)
                return;
            _theme_id = new_id;
            load_theme ();
            theme_changed ();
        }
    }

    /*\
    * * getting theme strings
    \*/

    internal string get_player_turn (Player who)
    {
        if (who == Player.HUMAN)
            return _(theme [theme_id].player1_turn);
        else
            return _(theme [theme_id].player2_turn);
    }

    internal string get_player_win (Player who)
    {
        if (who == Player.HUMAN)
            return _(theme [theme_id].player1_win);
        else
            return _(theme [theme_id].player2_win);
    }

    internal string get_player (Player who, bool with_colon)
    {
        if (with_colon)
            return _(who == Player.HUMAN ? theme [theme_id].player1_with_colon
                                         : theme [theme_id].player2_with_colon);
        else
            return _(who == Player.HUMAN ? theme [theme_id].player1
                                         : theme [theme_id].player2);
    }

    internal Gdk.RGBA get_grid_color ()
    {
        Gdk.RGBA color = Gdk.RGBA ();
        color.parse (theme [theme_id].grid_color);
        return color;
    }

    internal static string [] get_themes ()
    {
        string [] themes = {};
        for (uint8 i = 0; i < theme.length; i++)
            themes += _(theme [i].title);
        return themes;
    }

    /*\
    * * loading images
    \*/

    private Rsvg.Handle? tileset_handle = null;
    private Cairo.ImageSurface? background = null;

    internal bool has_background { get { return background != null; } }

    private void load_theme ()
    {
        string base_path = RESOURCE_PATH + "/themes/";
        try
        {
            Bytes bytes = resources_lookup_data (base_path + theme [theme_id].fname_tileset, ResourceLookupFlags.NONE);
            tileset_handle = new Rsvg.Handle.from_data (bytes.get_data ());
        }
        catch (Error e)
        {
            critical ("Unable to load tileset: %s", e.message);
            tileset_handle = null;
        }

        background = null;
        if (theme [theme_id].fname_bground != null)
        {
            Gdk.Texture texture = Gdk.Texture.from_resource (base_path + (!) theme [theme_id].fname_bground);
            var surface = new Cairo.ImageSurface (Cairo.Format.ARGB32, texture.get_width (), texture.get_height ());
            surface.flush ();
            unowned uint8 [] data = (uint8 []) surface.get_data ();
            texture.download (data, surface.get_stride ());
            surface.mark_dirty ();
            background = surface;
        }
    }

    /**
     * Renders the tileset of the current theme, for tiles of the given
     * logical size, on a surface with the given scale factor. The tiles
     * are laid out horizontally, see the Tile enum for the order.
     */
    internal Cairo.ImageSurface render_tileset (int tile_size, int scale_factor)
    {
        int scale = int.max (scale_factor, 1);
        int size  = int.max (tile_size, 1);
        var surface = new Cairo.ImageSurface (Cairo.Format.ARGB32, size * Tile.COUNT * scale, size * scale);
        surface.set_device_scale (scale, scale);

        if (tileset_handle != null)
        {
            var cr = new Cairo.Context (surface);
            Rsvg.Rectangle viewport = { 0.0, 0.0, size * Tile.COUNT, size };
            try
            {
                ((!) tileset_handle).render_document (cr, viewport);
            }
            catch (Error e)
            {
                warning ("Unable to render tileset: %s", e.message);
            }
        }
        return surface;
    }

    /**
     * Paints the board background in a rectangle of n_tiles × n_tiles tiles.
     * The first row is the one where the player chooses the column.
     */
    internal void paint_background (Cairo.Context cr, Cairo.ImageSurface tileset, int tile_size, uint8 n_tiles)
    {
        int board_size = tile_size * n_tiles;
        if (background != null)
        {
            /* the background image is made of a top row and of the board itself */
            Cairo.ImageSurface bg = (!) background;
            double bg_tile = bg.get_height () / 7.0;
            double bg_width = bg.get_width ();

            cr.save ();
            cr.rectangle (0.0, 0.0, board_size, tile_size);
            cr.clip ();
            cr.scale (board_size / bg_width, tile_size / bg_tile);
            cr.set_source_surface (bg, 0.0, 0.0);
            ((Cairo.Pattern) cr.get_source ()).set_filter (Cairo.Filter.GOOD);
            cr.paint ();
            cr.restore ();

            cr.save ();
            cr.rectangle (0.0, tile_size, board_size, board_size - tile_size);
            cr.clip ();
            cr.translate (0.0, tile_size);
            cr.scale (board_size / bg_width, (board_size - tile_size) / (bg.get_height () - bg_tile));
            cr.set_source_surface (bg, 0.0, - bg_tile);
            ((Cairo.Pattern) cr.get_source ()).set_filter (Cairo.Filter.GOOD);
            cr.paint ();
            cr.restore ();
        }
        else
        {
            for (uint8 row = 0; row < n_tiles; row++)
                for (uint8 col = 0; col < n_tiles; col++)
                    paint_tile (cr, tileset, tile_size, row == 0 ? Tile.CLEAR_CURSOR : Tile.CLEAR,
                                col * tile_size, row * tile_size);
        }
    }

    internal static void paint_tile (Cairo.Context cr, Cairo.ImageSurface tileset, int tile_size, Tile tile, double x, double y)
    {
        cr.save ();
        cr.rectangle (x, y, tile_size, tile_size);
        cr.clip ();
        cr.set_source_surface (tileset, x - (int) tile * tile_size, y);
        cr.paint ();
        cr.restore ();
    }

    /*\
    * * themes
    \*/

    private struct Theme
    {
        public string title;
        public string fname_tileset;
        public string? fname_bground;
        public string grid_color;
        public string player1;
        public string player2;
        public string player1_with_colon;
        public string player2_with_colon;
        public string player1_win;
        public string player2_win;
        public string player1_turn;
        public string player2_turn;
    }

    private const Theme theme [] = {
        {
            /* Translators: name of a black-on-white theme, for helping people with visual misabilities */
            N_("High Contrast"),
            "tileset_50x50_hcontrast.svg",
            null,
            "#000000",
            N_("Circle"),           N_("Cross"),
            N_("Circle:"),          N_("Cross:"),
            N_("Circle wins!"),     N_("Cross wins!"),
            N_("Circle’s turn"),    N_("Cross’s turn")
        },
        {
            /* Translators: name of a white-on-black theme, for helping people with visual misabilities */
            N_("High Contrast Inverse"),
            "tileset_50x50_hcinverse.svg",
            null,
            "#FFFFFF",
            N_("Circle"),           N_("Cross"),
            N_("Circle:"),          N_("Cross:"),
            N_("Circle wins!"),     N_("Cross wins!"),
            N_("Circle’s turn"),    N_("Cross’s turn")
        },
        {
            /* Translators: name of a red-versus-green theme */
            N_("Red and Green Marbles"),
            "tileset_50x50_faenza-glines-icon1.svg",
            "bg_toplight.png",
            "#727F8C",
            N_("Red"),              N_("Green"),
            N_("Red:"),             N_("Green:"),
            N_("Red wins!"),        N_("Green wins!"),
            N_("Red’s turn"),       N_("Green’s turn")
        },
        {
            /* Translators: name of a blue-versus-red theme */
            N_("Blue and Red Marbles"),
            "tileset_50x50_faenza-glines-icon2.svg",
            "bg_toplight.png",
            "#727F8C",
            N_("Blue"),             N_("Red"),
            N_("Blue:"),            N_("Red:"),
            N_("Blue wins!"),       N_("Red wins!"),
            N_("Blue’s turn"),      N_("Red’s turn")
        },
        {
            /* Translators: name of a red-versus-green theme with drawing on the tiles */
            N_("Stars and Rings"),
            "tileset_50x50_faenza-gnect-icon.svg",
            "bg_toplight.png",
            "#727F8C",
            N_("Red"),              N_("Green"),
            N_("Red:"),             N_("Green:"),
            N_("Red wins!"),        N_("Green wins!"),
            N_("Red’s turn"),       N_("Green’s turn")
        }
    };
}
