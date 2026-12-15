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

private class GameBoardView : Gtk.DrawingArea
{
    public Board        game_board    { private get; construct; }
    public ThemeManager theme_manager { private get; construct; }

    /* emitted when a column on the game board is clicked or tapped */
    internal signal void column_clicked (uint8 column);

    /* emitted when the pointer moves over another column */
    internal signal void column_hovered (uint8 column);

    internal GameBoardView (Board game_board, ThemeManager theme_manager)
    {
        Object (game_board: game_board, theme_manager: theme_manager);
    }

    construct
    {
        hexpand = true;
        vexpand = true;
        focusable = true;
        margin_start = margin_end = margin_top = margin_bottom = 12;

        /* Translators: accessible description of the game board */
        update_property (Gtk.AccessibleProperty.LABEL, _("Game board"), -1);

        set_draw_func (draw);
        resize.connect (on_resize);
        notify ["scale-factor"].connect (invalidate_tileset);
        theme_manager.theme_changed.connect (invalidate_tileset);

        init_pointer ();
    }

    /*\
    * * geometry
    \*/

    private int board_size = 0;
    private int tile_size = 0;
    private int board_x = 0;
    private int board_y = 0;

    private void on_resize (int width, int height)
    {
        int size = int.min (width, height);
        int new_tile_size = int.max (size / game_board.size, 1);
        if (new_tile_size != tile_size)
            invalidate_tileset ();
        tile_size = new_tile_size;
        board_size = tile_size * game_board.size;
        board_x = (width  - board_size) / 2;
        board_y = (height - board_size) / 2;
    }

    /*\
    * * drawing
    \*/

    private Cairo.ImageSurface? tileset = null;

    private void invalidate_tileset ()
    {
        tileset = null;
        queue_draw ();
    }

    private Cairo.ImageSurface get_tileset ()
    {
        if (tileset == null)
            tileset = theme_manager.render_tileset (tile_size, get_scale_factor ());
        return (!) tileset;
    }

    private void draw (Gtk.DrawingArea area, Cairo.Context cr, int width, int height)
    {
        if (tile_size <= 1)
            return;

        Cairo.ImageSurface tiles = get_tileset ();

        cr.save ();
        cr.translate (board_x, board_y);

        /* rounded corners */
        double radius = double.min (tile_size * 0.2, 12.0);
        rounded_rectangle (cr, 0.0, 0.0, board_size, board_size, radius);
        cr.clip ();

        theme_manager.paint_background (cr, tiles, tile_size, game_board.size);

        for (uint8 row = 0; row < /* BOARD_ROWS_PLUS_ONE */ game_board.size; row++)
            for (uint8 col = 0; col < /* BOARD_COLUMNS */ game_board.size; col++)
                paint_tile (cr, tiles, row, col);

        draw_grid (cr);
        cr.restore ();
    }

    private static void rounded_rectangle (Cairo.Context cr, double x, double y, double w, double h, double r)
    {
        cr.new_sub_path ();
        cr.arc (x + w - r, y + r,     r, - Math.PI / 2.0, 0.0);
        cr.arc (x + w - r, y + h - r, r, 0.0,             Math.PI / 2.0);
        cr.arc (x + r,     y + h - r, r, Math.PI / 2.0,   Math.PI);
        cr.arc (x + r,     y + r,     r, Math.PI,         3.0 * Math.PI / 2.0);
        cr.close_path ();
    }

    private inline void paint_tile (Cairo.Context cr, Cairo.ImageSurface tiles, uint8 row, uint8 col)
    {
        Player player = game_board [row, col];
        if (player == Player.NOBODY && row != 0)
            return;

        Tile tile;
        if (row == 0)
            switch (player)
            {
                case Player.HUMAN   : tile = Tile.PLAYER1_CURSOR; break;
                case Player.OPPONENT: tile = Tile.PLAYER2_CURSOR; break;
                default             : tile = Tile.CLEAR_CURSOR;   break;
            }
        else
            tile = player == Player.HUMAN ? Tile.PLAYER1 : Tile.PLAYER2;

        ThemeManager.paint_tile (cr, tiles, tile_size, tile, col * tile_size, row * tile_size);
    }

    private inline void draw_grid (Cairo.Context cr)
    {
        const double dashes [] = { 4.0, 4.0 };

        cr.save ();
        Gdk.cairo_set_source_rgba (cr, theme_manager.get_grid_color ());
        cr.set_line_width (1.0);
        cr.set_line_cap (Cairo.LineCap.BUTT);
        cr.set_line_join (Cairo.LineJoin.MITER);
        cr.set_dash (dashes, /* offset */ 0.0);

        for (uint8 i = 1; i < /* BOARD_SIZE */ game_board.size; i++)
        {
            double line_offset = i * tile_size + 0.5;
            // vertical lines
            cr.move_to (line_offset, 0.0);
            cr.line_to (line_offset, board_size);
            // horizontal lines
            cr.move_to (0.0,        line_offset);
            cr.line_to (board_size, line_offset);
        }
        cr.stroke ();

        /* separator line at the top */
        cr.set_dash (null, /* offset */ 0.0);
        cr.move_to (0.0,        tile_size + 0.5);
        cr.line_to (board_size, tile_size + 0.5);
        cr.stroke ();
        cr.restore ();
    }

    /*\
    * * mouse and touch play
    \*/

    private void init_pointer ()
    {
        var click_controller = new Gtk.GestureClick ();
        click_controller.set_button (/* all buttons */ 0);
        click_controller.pressed.connect (on_click);
        add_controller (click_controller);

        var motion_controller = new Gtk.EventControllerMotion ();
        motion_controller.motion.connect (on_motion);
        add_controller (motion_controller);
    }

    private void on_click (Gtk.GestureClick controller, int n_press, double x, double y)
    {
        uint button = controller.get_current_button ();
        if (button != Gdk.BUTTON_PRIMARY && button != Gdk.BUTTON_SECONDARY)
            return;

        grab_focus ();

        uint8 col;
        if (get_column (x, y, out col))
            column_clicked (col);
    }

    private uint8 last_hovered_column = uint8.MAX;
    private void on_motion (Gtk.EventControllerMotion controller, double x, double y)
    {
        uint8 col;
        if (!get_column (x, y, out col) || col == last_hovered_column)
            return;
        last_hovered_column = col;
        column_hovered (col);
    }

    private inline bool get_column (double x, double y, out uint8 col)
    {
        col = 0;
        if (tile_size <= 0 || x < board_x || y < board_y)
            return false;

        int _col = (int) ((x - board_x) / tile_size);
        int _row = (int) ((y - board_y) / tile_size);
        if (_col < 0 || _col > /* BOARD_COLUMNS_MINUS_ONE */ game_board.size - 1)
            return false;
        if (_row < 0 || _row > /* BOARD_ROWS */ game_board.size - 1)
            return false;

        col = (uint8) _col;
        return true;
    }
}
