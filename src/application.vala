/* -*- Mode: vala; tab-width: 4; indent-tabs-mode: nil; c-basic-offset: 4 -*- */
/*
   This file is part of Four-in-a-row.

   Copyright © 2018 Jacob Humphrey
   Copyright © 2019 Arnaud Bonatti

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

private class FourInARow : Adw.Application
{
    private GLib.Settings settings;

    /* Translators: application name, as used in the window manager, the window title, the about dialog... */
    private const string PROGRAM_NAME = _("Four-in-a-row");
    private const uint SPEED_BLINK = 150;
    private const uint SPEED_MOVE = 35;
    private const uint SPEED_DROP = 20;
    private const uint COMPUTER_INITIAL_DELAY = 1200;
    private const uint COMPUTER_MOVE_DELAY = 600;

    private enum AnimID {
        NONE,
        MOVE,
        DROP,
        BLINK,
        HINT
    }

    // game status
    private bool gameover = true;
    private Player player = Player.NOBODY;
    private Player winner = Player.NOBODY;
    private Player last_first_player = Player.NOBODY;
    private Board game_board;
    private bool one_player_game;
    private Difficulty ai_level;
    private uint playgame_timeout = 0;

    // widgets
    private Scorebox scorebox;
    private GameBoardView game_board_view;
    private GameWindow window;

    // game state
    private string vstr;
    private uint8 moves;
    private uint8 column;
    private uint8 column_moveto;
    private uint8 row;
    private uint8 row_dropto;

    // animation
    private AnimID anim = AnimID.NONE;
    private uint8 [,] blink_lines = {{}};
    private uint8 blink_line = 0;   // index of currently blinking line in blink_lines
    private Player blink_t = Player.NOBODY;
    private uint8 blink_n = 0;
    private bool blink_on = false;
    private uint timeout = 0;

    /* settings */
    public int  keypress_drop   { private get; set; }
    public int  keypress_right  { private get; set; }
    public int  keypress_left   { private get; set; }
    public bool sound_on        { private get; set; }

    private ThemeManager theme_manager;

    private static string? level = null;
    private static int size = 7;
    private static int target = 4;
    private static bool? sound = null;

    private const OptionEntry [] option_entries =
    {
        /* Translators: command-line option description, see 'four-in-a-row --help' */
        { "level", 'l', OptionFlags.NONE, OptionArg.STRING, ref level,          N_("Set the level of the computer’s AI"),

        /* Translators: in the command-line options description, text to indicate the user should specify a level, see 'four-in-a-row --help' */
                                                                                N_("LEVEL") },

        /* Translators: command-line option description, see 'four-in-a-row --help' */
        { "mute", 0, OptionFlags.NONE, OptionArg.NONE, null,                    N_("Turn off the sound"), null },

        /* Translators: command-line option description, see 'four-in-a-row --help' */
        { "size", 's', OptionFlags.NONE, OptionArg.INT, ref size,               N_("Size of the board"),

        /* Translators: in the command-line options description, text to indicate the user should specify a size, see 'four-in-a-row --help' */
                                                                                N_("SIZE") },

        /* Translators: command-line option description, see 'four-in-a-row --help' */
        { "target", 't', OptionFlags.NONE, OptionArg.INT, ref target,           N_("Length of a winning line"),

        /* Translators: in the command-line options description, text to indicate the user should specify the line length, see 'four-in-a-row --help' */
                                                                                N_("TARGET") },

        /* Translators: command-line option description, see 'four-in-a-row --help' */
        { "unmute", 0, OptionFlags.NONE, OptionArg.NONE, null,                  N_("Turn on the sound"), null },

        /* Translators: command-line option description, see 'four-in-a-row --help' */
        { "version", 'v', OptionFlags.NONE, OptionArg.NONE, null,               N_("Print release version and exit"), null },
        {}
    };

    private const GLib.ActionEntry app_entries [] =
    {
        { "new-game",           on_new_game         },
        { "start-game",         on_start_game       },
        { "undo",               on_game_undo        },
        { "hint",               on_game_hint        },
        { "next-round",         on_next_round       },
        { "give-up",            on_give_up          },
        { "scores",             on_game_scores      },
        { "toggle-game-menu",   on_toggle_game_menu },
        { "quit",               on_game_exit        },
        { "help",               on_help_contents    },
        { "about",              on_help_about       }
    };

    private static int main (string [] args)
    {
        Intl.setlocale ();
        Intl.bindtextdomain (GETTEXT_PACKAGE, LOCALEDIR);
        Intl.bind_textdomain_codeset (GETTEXT_PACKAGE, "UTF-8");
        Intl.textdomain (GETTEXT_PACKAGE);

        Environment.set_application_name (PROGRAM_NAME);

        return new FourInARow ().run (args);
    }

    private FourInARow ()
    {
        Object (application_id: APP_ID,
                flags: ApplicationFlags.DEFAULT_FLAGS,
                resource_base_path: RESOURCE_PATH);

        add_main_option_entries (option_entries);
    }

    protected override int handle_local_options (GLib.VariantDict options)
    {
        if (options.contains ("version"))
        {
            /* NOTE: Is not translated so can be easily parsed */
            stdout.printf ("%1$s %2$s\n", "claude-four-in-a-row", VERSION);
            return Posix.EXIT_SUCCESS;
        }

        if (size < 4)
        {
            /* Translators: command-line error message, displayed for an incorrect game size request; try 'four-in-a-row -s 2' */
            stderr.printf ("%s\n", _("Size must be at least 4."));
            return Posix.EXIT_FAILURE;
        }
        if (size > 16)
        {
            /* Translators: command-line error message, displayed for an incorrect game size request; try 'four-in-a-row -s 17' */
            stderr.printf ("%s\n", _("Size must not be more than 16."));
            return Posix.EXIT_FAILURE;
        }

        if (target < 3)
        {
            /* Translators: command-line error message, displayed for an incorrect line length request; try 'four-in-a-row -t 2' */
            stderr.printf ("%s\n", _("Lines must be at least 3 tiles."));
            return Posix.EXIT_FAILURE;
        }
        if (target > size - 1)
        {
            /* Translators: command-line error message, displayed for an incorrect line length request; try 'four-in-a-row -t 8' */
            stderr.printf ("%s\n", _("Lines cannot be longer than board height or width."));
            return Posix.EXIT_FAILURE;
        }

        if (options.contains ("mute"))
            sound = false;
        else if (options.contains ("unmute"))
            sound = true;

        /* Activate */
        return -1;
    }

    protected override void startup ()
    {
        base.startup ();

        Gtk.Window.set_default_icon_name (APP_ID);

        settings = new GLib.Settings (APP_ID);

        if ((sound != null) || (level != null))
        {
            settings.delay ();

            if (sound != null)
                settings.set_boolean ("sound", (!) sound);

            if (level != null)
            {
                switch ((!) level)
                {
                    case "1":
                    case "easy":
                    case "one":     settings.set_int ("opponent", 1); break;

                    case "2":
                    case "medium":
                    case "two":     settings.set_int ("opponent", 2); break;

                    case "3":
                    case "hard":
                    case "three":   settings.set_int ("opponent", 3); break;

                    default:
                        /* Translators: command-line error message, displayed for an incorrect level request; try 'four-in-a-row -l 5' */
                        stderr.printf ("%s\n", _("Level should be 1 (easy), 2 (medium) or 3 (hard). Settings unchanged."));
                        break;
                }
            }
            settings.apply ();
        }

        game_board = new Board ((uint8) size, (uint8) target);
        clear_board ();

        settings.bind ("key-drop",  this, "keypress-drop",  SettingsBindFlags.GET | SettingsBindFlags.NO_SENSITIVITY);
        settings.bind ("key-right", this, "keypress-right", SettingsBindFlags.GET | SettingsBindFlags.NO_SENSITIVITY);
        settings.bind ("key-left",  this, "keypress-left",  SettingsBindFlags.GET | SettingsBindFlags.NO_SENSITIVITY);
        settings.bind ("sound",     this, "sound-on",       SettingsBindFlags.GET | SettingsBindFlags.NO_SENSITIVITY);

        theme_manager = new ThemeManager ();
        settings.bind ("theme-id", theme_manager, "theme-id", SettingsBindFlags.GET | SettingsBindFlags.NO_SENSITIVITY);

        /* UI parts */
        game_board_view = new GameBoardView (game_board, theme_manager);
        window = new GameWindow (this, settings, theme_manager, game_board_view);
        scorebox = new Scorebox (theme_manager);

        theme_manager.theme_changed.connect (prompt_player);

        add_actions ();

        /* game interaction */
        game_board_view.column_clicked.connect (column_clicked_cb);
        game_board_view.column_hovered.connect (column_hovered_cb);
        init_keyboard ();

        prompt_player ();
        game_reset (/* reload settings */ true);
    }

    private SimpleAction undo_action;
    private SimpleAction hint_action;
    private SimpleAction next_round_action;
    private SimpleAction give_up_action;
    private SimpleAction scores_action;

    private inline void add_actions ()
    {
        add_action (settings.create_action ("sound"));
        add_action (settings.create_action ("theme-id"));

        add_action_entries (app_entries, this);

        undo_action       = (SimpleAction) lookup_action ("undo");
        hint_action       = (SimpleAction) lookup_action ("hint");
        next_round_action = (SimpleAction) lookup_action ("next-round");
        give_up_action    = (SimpleAction) lookup_action ("give-up");
        scores_action     = (SimpleAction) lookup_action ("scores");

        undo_action.set_enabled (false);
        hint_action.set_enabled (false);
        next_round_action.set_enabled (false);
        scores_action.set_enabled (false);

        set_accels_for_action ("app.new-game",          {        "<Control>n"   });
        set_accels_for_action ("app.start-game",        { "<Shift><Control>n"   });
        set_accels_for_action ("app.quit",              {        "<Control>q"   });
        set_accels_for_action ("app.hint",              {        "<Control>h"   });
        set_accels_for_action ("app.undo",              {        "<Control>z"   });
        set_accels_for_action ("app.toggle-game-menu",  {        "<Control>F10" });
        set_accels_for_action ("app.help",              {                 "F1"  });
        set_accels_for_action ("app.about",             {          "<Shift>F1"  });
    }

    protected override void activate ()
    {
        window.present ();
        game_board_view.grab_focus ();
    }


    /*\
    * * various
    \*/

    internal void game_reset (bool reload_settings)
    {
        stop_anim ();
        if (playgame_timeout != 0)
        {
            Source.remove (playgame_timeout);
            playgame_timeout = 0;
        }

        allow_undo (false);
        allow_hint (false);

        set_gameover (false);

        if (reload_settings)
        {
            one_player_game = settings.get_int ("num-players") == 1;
            scorebox.new_match (one_player_game);

            if (one_player_game)
            {
                player = settings.get_string ("first-player") == "computer" ? Player.OPPONENT : Player.HUMAN;
                last_first_player = player;
                // we keep inverting that, because it would be surprising that all people use the "next round" thing
                settings.set_string ("first-player", player == Player.HUMAN ? "computer" : "human");
                switch (settings.get_int ("opponent"))
                {
                    case 1 : ai_level = Difficulty.EASY;    break;
                    case 2 : ai_level = Difficulty.MEDIUM;  break;
                    default: ai_level = Difficulty.HARD;    break;
                }
            }
            else
            {
                last_first_player = Player.NOBODY;
                switch_players ();
            }
        }
        else
            switch_players ();

        winner = NOBODY;
        column = (/* BOARD_COLUMNS */ size % 2 == 0 && Gtk.Widget.get_default_direction () == Gtk.TextDirection.LTR)
                    ? /* BOARD_COLUMNS */ (uint8) size / 2 - 1
                    : /* BOARD_COLUMNS */ (uint8) size / 2;
        column_moveto = column;
        row = 0;
        row_dropto = 0;

        clear_board ();
        set_status_message (null);
        game_board_view.queue_draw ();

        move_cursor (column);
        prompt_player ();
        if (!is_player_human ())
        {
            playgame_timeout = Timeout.add (COMPUTER_INITIAL_DELAY, () => {
                    playgame_timeout = 0;
                    uint8 c = AI.playgame ((uint8) size, ai_level, vstr, (uint8) target);
                    if (c >= /* BOARD_COLUMNS */ size) // c could be uint8.MAX if board is full
                        return Source.REMOVE;
                    process_move (c);
                    return Source.REMOVE;
                });
        }
    }

    private void switch_players ()
    {
        switch (last_first_player)
        {
            case Player.HUMAN   : player = Player.OPPONENT; break;
            case Player.OPPONENT:
            case Player.NOBODY  : player = Player.HUMAN; break;
        }
        last_first_player = player;
    }

    private void blink_winner (uint8 n)   /* blink the winner's line(s) n times */
    {
        if (winner == Player.NOBODY || timeout != 0)
            return;

        blink_t = winner;

        if (game_board.is_line_at (winner, row, column, out blink_lines))
        {
            anim = AnimID.BLINK;
            blink_on = false;
            blink_n = 2 * n;
            blink_line = 0;
            var temp = new Animate (0, this, 2 * n);
            timeout = Timeout.add (SPEED_BLINK, temp.exec);
        }
    }

    private inline void draw_line (uint8 _r1, uint8 _c1, uint8 _r2, uint8 _c2, Player owner)
    {
        /* draw a line of 'tile' from r1,c1 to r2,c2 */

        bool done = false;
        int8 d_row;
        int8 d_col;

        int8 r1 = (int8) _r1;
        int8 c1 = (int8) _c1;
        int8 r2 = (int8) _r2;
        int8 c2 = (int8) _c2;

        if (r1 < r2)        d_row =  1;
        else if (r1 > r2)   d_row = -1;
        else                d_row =  0;

        if (c1 < c2)        d_col =  1;
        else if (c1 > c2)   d_col = -1;
        else                d_col =  0;

        do
        {
            done = (r1 == r2 && c1 == c2);
            game_board [r1, c1] = owner;
            if (r1 != r2)
                r1 += d_row;
            if (c1 != c2)
                c1 += d_col;
        }
        while (!done);
        game_board_view.queue_draw ();
    }

    private void prompt_player ()
    {
        bool human = is_player_human ();

        allow_hint (human && !gameover);
        scores_action.set_enabled (!scorebox.is_first_game ());

        if (one_player_game)
            allow_undo ((human && moves > 1) || (!human && gameover));
        else
            allow_undo (moves > 0);

        if (gameover && winner == Player.NOBODY)
        {
            if (scorebox.is_first_game ())
                set_status_message (null);
            else
                /* Translators: text displayed on game end in the headerbar/actionbar, if the game is a tie */
                set_status_message (_("It’s a draw!"));
            window.set_player (Player.NOBODY);
            return;
        }

        if (one_player_game)
        {
            if (gameover)
            {
                window.set_player (Player.NOBODY);
                if (human)
                    /* Translators: text displayed on a one-player game end in the headerbar/actionbar, if the human player won */
                    set_status_message (_("You win!"));
                else
                    /* Translators: text displayed on a one-player game end in the headerbar/actionbar, if the computer player won */
                    set_status_message (_("I win!"));
            }
            else
            {
                if (human)
                {
                    window.set_player (Player.HUMAN);
                    /* Translators: text displayed during a one-player game in the headerbar/actionbar, if it is the human player's turn */
                    set_status_message (_("Your Turn"));
                }
                else
                {
                    window.set_player (Player.OPPONENT);
                    /* Translators: text displayed during a one-player game in the headerbar/actionbar, if it is the computer player's turn */
                    set_status_message (_("I’m Thinking…"));
                }
            }
        }
        else
        {
            if (gameover)
            {
                window.set_player (Player.NOBODY);
                set_status_message (theme_manager.get_player_win (player));
            }
            else
            {
                // player can be NOBODY
                Player current_player = player == HUMAN ? Player.HUMAN : Player.OPPONENT;
                window.set_player (current_player);
                set_status_message (theme_manager.get_player_turn (current_player));
            }
        }
    }

    private void swap_player ()
    {
        player = (player == Player.HUMAN) ? Player.OPPONENT : Player.HUMAN;
        move_cursor (column);
        prompt_player ();
    }

    private void process_move3 (uint8 c)
    {
        play_sound (SoundID.DROP);

        vstr += (c + 1).to_string ();
        moves++;

        check_game_state ();

        if (gameover)
        {
            scorebox.win (winner);
            prompt_player ();
            if (winner != Player.NOBODY)
                blink_winner (3);
            window.focus_new_game_button ();
        }
        else
        {
            swap_player ();
            if (!is_player_human ())
            {
                playgame_timeout = Timeout.add (COMPUTER_MOVE_DELAY, () => {
                        playgame_timeout = 0;
                        uint8 col = AI.playgame ((uint8) size, ai_level, vstr, (uint8) target);
                        if (col >= /* BOARD_COLUMNS */ size)   // c could be uint8.MAX if the board is full
                        {
                            set_gameover (true);
                            return Source.REMOVE;
                        }
                        process_move (col);
                        return Source.REMOVE;
                    });
            }
        }
    }

    private inline void check_game_state ()
    {
        if (game_board.is_line_at (player, row, column))
        {
            set_gameover (true);
            winner = player;
            if (one_player_game)
                play_sound (is_player_human () ? SoundID.YOU_WIN : SoundID.I_WIN);
            else
                play_sound (SoundID.PLAYER_WIN);
            allow_hint (false);
        }
        else if (moves == /* BOARD_ROWS */ (size - 1) * /* BOARD_COLUMNS */ size)
        {
            set_gameover (true);
            winner = NOBODY;
            play_sound (SoundID.DRAWN_GAME);
        }
    }

    private bool is_player_human ()
    {
        if (one_player_game)
            return player == Player.HUMAN;
        else
            return true;
    }

    private void process_move2 (uint8 c)
    {
        uint8 r = game_board.first_empty_row (c);
        if (r != 0)
        {
            row = 0;
            row_dropto = r;
            anim = AnimID.DROP;
            var temp = new Animate (c, this);
            timeout = Timeout.add (SPEED_DROP, temp.exec);
        }
        else
            play_sound (SoundID.COLUMN_FULL);
    }

    private void process_move (uint8 c)
    {
        if (timeout != 0)
        {
            Timeout.add (SPEED_DROP, () => {
                    process_move (c);
                    return Source.REMOVE;
                });
            return;
        }

        column_moveto = c;
        anim = AnimID.MOVE;
        var temp = new Animate (c, this);
        timeout = Timeout.add (SPEED_DROP, temp.exec);
    }

    private inline void drop ()
    {
        Player tile = player == Player.HUMAN ? Player.HUMAN : Player.OPPONENT;

        game_board [row, column] = Player.NOBODY;
        row++;
        game_board [row, column] = tile;
        game_board_view.queue_draw ();
    }

    private inline void move (uint8 c)
    {
        game_board [0, column] = Player.NOBODY;

        column = c;
        game_board [0, c] = player == Player.HUMAN ? Player.HUMAN : Player.OPPONENT;

        game_board_view.queue_draw ();
    }

    private void move_cursor (uint8 c)
    {
        move (c);
        column = column_moveto = c;
        row = row_dropto = 0;
    }

    private void set_status_message (string? message)
    {
        window.set_status (message);
    }

    private void stop_anim ()
    {
        if (timeout == 0)
            return;
        anim = AnimID.NONE;
        Source.remove (timeout);
        timeout = 0;
    }

    private void clear_board ()
    {
        game_board.clear ();
        moves = 0;
        vstr = "";
    }

    private class Animate
    {
        private uint8 c;
        private unowned FourInARow application;
        private uint8 blink_n_times;

        internal Animate (uint8 c, FourInARow application, uint8 blink_n_times = 0)
        {
            this.c = c;
            this.application = application;
            this.blink_n_times = blink_n_times;
        }

        internal bool exec ()
        {
            switch (application.anim)
            {
                case AnimID.NONE:
                    return false;

                case AnimID.HINT:
                case AnimID.MOVE:
                    if (application.column < application.column_moveto)
                        application.move (application.column + 1);
                    else if (application.column > application.column_moveto)
                        application.move (application.column - 1);
                    else
                    {
                        application.timeout = 0;
                        if (application.anim == AnimID.MOVE)
                        {
                            application.anim = AnimID.NONE;
                            application.process_move2 (c);
                        }
                        else
                            application.anim = AnimID.NONE;
                        return false;
                    }
                    return true;

                case AnimID.DROP:
                    if (application.row < application.row_dropto)
                        application.drop ();
                    else
                    {
                        application.anim = AnimID.NONE;
                        application.timeout = 0;
                        application.process_move3 (c);
                        return false;
                    }
                    return true;

                case AnimID.BLINK:
                    application.draw_line (/* row 1 */ application.blink_lines [application.blink_line, 0],
                                           /* col 1 */ application.blink_lines [application.blink_line, 1],
                                           /* row 2 */ application.blink_lines [application.blink_line, 2],
                                           /* col 2 */ application.blink_lines [application.blink_line, 3],
                                           /* tile */  application.blink_on ? application.blink_t : Player.NOBODY);
                    application.blink_n--;
                    if (application.blink_n == 0 && application.blink_on)
                    {
                        if (application.blink_line >= application.blink_lines.length [0] - 1)
                        {
                            application.anim = AnimID.NONE;
                            application.timeout = 0;
                            return false;
                        }
                        else
                        {
                            application.blink_line++;
                            application.blink_n += blink_n_times;
                        }
                    }
                    application.blink_on = !application.blink_on;
                    return true;

                default: assert_not_reached ();
            }
        }
    }

    /*\
    * * actions
    \*/

    private void allow_undo (bool allow)
    {
        undo_action.set_enabled (allow);
    }

    private void allow_hint (bool allow)
    {
        hint_action.set_enabled (allow);
    }

    private void set_gameover (bool new_value)
    {
        gameover = new_value;
        next_round_action.set_enabled (new_value);
        give_up_action.set_enabled (!new_value);
    }

    private void on_new_game ()
    {
        window.show_new_game_page ();
    }

    private void on_start_game ()
    {
        if (window.game_page_visible)
            return;
        stop_anim ();
        game_reset (/* reload settings */ true);
        window.show_game_page ();
    }

    private void on_game_hint ()
    {
        if (!window.game_page_visible || timeout != 0 || gameover || !is_player_human ())
            return;

        allow_hint (false);
        allow_undo (false);

        /* Translators: text *briefly* displayed in the headerbar/actionbar, when a hint is requested */
        set_status_message (_("I’m Thinking…"));

        uint8 c = AI.playgame ((uint8) size, Difficulty.HARD, vstr, (uint8) target);
        if (c >= /* BOARD_COLUMNS */ size)  // c could be uint8.MAX if the board is full
            return;

        column_moveto = c;
        anim = AnimID.HINT;
        var temp = new Animate (0, this);
        timeout = Timeout.add (SPEED_MOVE, temp.exec);

        /* Translators: text displayed in the headerbar/actionbar, when a hint is requested; the %d is replaced by the number of the suggested column */
        set_status_message (_("Hint: Column %d").printf (c + 1));

        if (moves <= 0 || (moves == 1 && one_player_game))
            allow_undo (false);
        else
            allow_undo (true);
    }

    private void on_game_undo ()
    {
        if (!window.game_page_visible || timeout != 0 || moves == 0)
            return;
        if (playgame_timeout != 0)
        {
            Source.remove (playgame_timeout);
            playgame_timeout = 0;
        }

        moves--;
        uint8 c = (uint8) int.parse (vstr [moves].to_string ()) /* string indicates columns between 1 and BOARD_COLUMNS */ - 1;
        uint8 r = game_board.first_empty_row (c) + 1;
        vstr = vstr [0:moves];

        if (gameover)
        {
            scorebox.unwin ();
            set_gameover (false);
            prompt_player ();
        }
        else
            swap_player ();
        move_cursor (c);

        game_board [r, c] = Player.NOBODY;

        if (one_player_game
         && !is_player_human ()
         && moves > 0)
        {
            moves--;
            c = (uint8) int.parse (vstr [moves].to_string ()) /* string indicates columns between 1 and BOARD_COLUMNS */ - 1;
            r = game_board.first_empty_row (c) + 1;
            vstr = vstr [0:moves];
            swap_player ();
            move_cursor (c);
            game_board [r, c] = Player.NOBODY;
        }
        game_board_view.queue_draw ();
        prompt_player ();
    }

    private void on_game_scores ()
    {
        scorebox.present (window);
    }

    private void on_toggle_game_menu ()
    {
        window.toggle_game_menu ();
    }

    private void on_game_exit ()
    {
        stop_anim ();
        quit ();
    }

    private void on_give_up ()
    {
        if (gameover)
            return;
        scorebox.give_up (player);
        game_reset (/* reload settings */ false);
    }

    private void on_next_round ()
    {
        if (!gameover)
            return;
        game_reset (/* reload settings */ false);
    }

    /*\
    * * game interaction
    \*/

    private inline void init_keyboard ()
    {
        var key_controller = new Gtk.EventControllerKey ();
        key_controller.key_pressed.connect (on_board_key_pressed);
        game_board_view.add_controller (key_controller);
    }

    private bool on_board_key_pressed (Gtk.EventControllerKey controller, uint keyval, uint keycode, Gdk.ModifierType state)
    {
        Gdk.Event? event = controller.get_current_event ();
        if (event != null && ((Gdk.KeyEvent) (!) event).is_modifier ())
            return false;
        if ((state & (Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.ALT_MASK | Gdk.ModifierType.SUPER_MASK)) != 0)
            return false;

        string key = (!) (Gdk.keyval_name (keyval) ?? "");
        if (key == "" || key == "Tab" || key == "ISO_Left_Tab" || key == "Escape" || key.has_prefix ("F"))
            return false;

        if (timeout != 0
         || (!gameover && !is_player_human ()))
            return true;

        if (gameover)
        {
            blink_winner (2);
            return true;
        }

        if (key == "Left" || key == "KP_Left" || keyval == keypress_left)
        {
            if (column == 0)
                return true;
            column_moveto--;
            move_cursor (column_moveto);
        }
        else if (key == "Right" || key == "KP_Right" || keyval == keypress_right)
        {
            if (column >= /* BOARD_COLUMNS_MINUS_ONE */ size - 1)
                return true;
            column_moveto++;
            move_cursor (column_moveto);
        }
        else if (key == "space" || key == "Return" || key == "KP_Enter" || key == "Down" || key == "KP_Down" || keyval == keypress_drop)
            process_move (column);
        else
        {
            uint32 ch = Gdk.keyval_to_unicode (keyval);
            if (ch >= '1' && ch <= '9' && ch - '1' < size)
                process_move ((uint8) (ch - '1'));
        }

        return true;
    }

    private void column_clicked_cb (uint8 column)
    {
        if (gameover && timeout == 0)
            blink_winner (2);
        else if (!gameover && is_player_human () && timeout == 0)
            process_move (column);
    }

    private void column_hovered_cb (uint8 col)
    {
        if (gameover || !is_player_human () || timeout != 0 || col == column)
            return;
        move_cursor (col);
    }

    /*\
    * * help and about
    \*/

    private void on_help_about ()
    {
        string [] developers = {
            "Tim Musson <trmusson@ihug.co.nz>",
            "David Neary <bolsh@gimp.org>",
            "Nikhar Agrawal <nikharagrawal2006@gmail.com>",
            "Jacob Humphrey <jacob.ryan.humphrey@gmail.com>",
            "Arnaud Bonatti <arnaud.bonatti@gmail.com>",
            "Sabri Ünal"
        };

        string [] artists = {
            "Alan Horkan",
            "Anatol Drlicek",
            /* Translators: in the About dialog, indication about some themes origin */
            _("Based on the Faenza icon theme by Matthieu James")
        };

        string [] documenters = { "Timothy Musson" };

        /* Translators: text crediting a maintainer, in the about dialog text */
        string copyright = _("Copyright \xc2\xa9 1999-2008 – Tim Musson and David Neary") + "\n"
        /* Translators: text crediting a maintainer, in the about dialog text */
                         + _("Copyright \xc2\xa9 2014 – Michael Catanzaro") + "\n"
        /* Translators: text crediting a maintainer, in the about dialog text */
                         + _("Copyright \xc2\xa9 2018 – Jacob Humphrey") + "\n"
        /* Translators: text crediting a maintainer, in the about dialog text; the %u are replaced with the years of start and end */
                         + _("Copyright \xc2\xa9 %u-%u – Arnaud Bonatti").printf (2019, 2020) + "\n"
                         + "Copyright \xc2\xa9 2026 – Sabri Ünal";

        var about = new Adw.AboutDialog ();
        about.application_name = PROGRAM_NAME;
        about.application_icon = APP_ID;
        about.developer_name = "Sabri Ünal";
        about.version = VERSION;
        about.copyright = copyright;
        about.license_type = Gtk.License.GPL_3_0;
        /* Translators: about dialog text, introducing the game */
        about.comments = _("Connect four in a row to win");
        about.developers = developers;
        about.artists = artists;
        about.documenters = documenters;
        /* Translators: about dialog text; this string should be replaced by a text crediting yourselves and your translation team, or should be left empty. Do not translate literally! */
        about.translator_credits = _("translator-credits");
        about.website = "https://github.com/sabriunal/claude-four-in-a-row";
        about.issue_url = "https://github.com/sabriunal/claude-four-in-a-row/issues";
        about.present (window);
    }

    private void on_help_contents ()
    {
        /* The help: URI is handled by the desktop, out of the Flatpak sandbox: other desktops than GNOME
         * (KDE for example) do not open it, and even Yelp cannot see the help installed in the sandbox.
         * The GNOME runtime ships Yelp, so start it from inside, where the help is installed. */
        string? yelp = Environment.find_program_in_path ("yelp");
        if (yelp == null)
        {
            warning ("Failed to show help: Yelp is not installed");
            return;
        }
        try
        {
            new Subprocess.newv ({ (!) yelp, "help:claude-four-in-a-row" }, SubprocessFlags.NONE);
        }
        catch (Error e)
        {
            warning ("Failed to show help: %s", e.message);
        }
    }

    /*\
    * * sound
    \*/

    private enum SoundID {
        DROP,
        I_WIN,
        YOU_WIN,
        PLAYER_WIN,
        DRAWN_GAME,
        COLUMN_FULL;
    }

    private HashTable<string, Gtk.MediaFile> sounds = new HashTable<string, Gtk.MediaFile> (str_hash, str_equal);

    private void play_sound (SoundID id)
    {
        if (!sound_on)
            return;

        string name;
        switch (id)
        {
            case SoundID.DROP:          name = "slide";     break;
            case SoundID.I_WIN:         name = "reverse";   break;
            case SoundID.YOU_WIN:       name = "bonus";     break;
            case SoundID.PLAYER_WIN:    name = "bonus";     break;
            case SoundID.DRAWN_GAME:    name = "reverse";   break;
            case SoundID.COLUMN_FULL:   name = "bad";       break;
            default: assert_not_reached ();
        }

        Gtk.MediaFile? media = sounds.lookup (name);
        if (media == null)
        {
            media = Gtk.MediaFile.for_resource (@"$RESOURCE_PATH/sounds/$name.ogg");
            sounds.insert (name, (!) media);
        }
        Gtk.MediaFile stream = (!) media;
        if (stream.get_error () != null)
            return;
        if ((stream.playing || stream.ended) && stream.is_seekable ())
            stream.seek (0);
        stream.play ();
    }
}
