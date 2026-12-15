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

[GtkTemplate (ui = "/io/github/sabriunal/claude-four-in-a-row/ui/scorebox.ui")]
private class Scorebox : Adw.Dialog
{
    [GtkChild] private unowned Adw.ActionRow row_top;
    [GtkChild] private unowned Adw.ActionRow row_mid;
    [GtkChild] private unowned Gtk.Label label_score_top;
    [GtkChild] private unowned Gtk.Label label_score_mid;
    [GtkChild] private unowned Gtk.Label label_score_end;

    public ThemeManager theme_manager { private get; construct; }

    internal Scorebox (ThemeManager theme_manager)
    {
        Object (theme_manager: theme_manager);
    }

    construct
    {
        theme_manager.theme_changed.connect (update);
        update ();
    }

    private void update ()
    {
        Player top = scores [Player.HUMAN] >= scores [Player.OPPONENT] ? Player.HUMAN : Player.OPPONENT;
        Player mid = top == Player.HUMAN ? Player.OPPONENT : Player.HUMAN;

        row_top.title = get_player_name (top);
        row_mid.title = get_player_name (mid);
        label_score_top.label = scores [top].to_string ();
        label_score_mid.label = scores [mid].to_string ();
        label_score_end.label = scores [Player.NOBODY].to_string ();
    }

    private string get_player_name (Player player)
    {
        if (!one_player_game)
            return theme_manager.get_player (player, /* with colon */ true);
        if (player == Player.HUMAN)
            /* Translators: in the Scores dialog, label of the line where is indicated the number of games won by the human player */
            return _("You:");
        else
            /* Translators: in the Scores dialog, label of the line where is indicated the number of games won by the computer player */
            return _("Me:");
    }

    /*\
    * * score management
    \*/

    private bool one_player_game = false;
    private Player last_winner = Player.NOBODY;
    private uint [] scores = { /* draw */ 0, /* human */ 0, /* opponent */ 0 };

    internal void new_match (bool _one_player_game)
    {
        scores = { 0, 0, 0 };
        last_winner = Player.NOBODY;
        one_player_game = _one_player_game;
        update ();
    }

    internal void give_up (Player player)
    {
        if (player == Player.HUMAN)
            scores [Player.OPPONENT]++;
        else if (player == Player.OPPONENT)
            scores [Player.HUMAN]++;
        else
            return;
        update ();
    }

    internal void win (Player player)
    {
        scores [player]++;
        last_winner = player;
        update ();
    }

    internal void unwin ()
    {
        if (scores [last_winner] > 0)
            scores [last_winner]--;
        last_winner = Player.NOBODY;
        update ();
    }

    internal bool is_first_game ()
    {
        return scores [Player.HUMAN] + scores [Player.OPPONENT] + scores [Player.NOBODY] == 0;
    }
}
