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

[GtkTemplate (ui = "/io/github/sabriunal/claude-four-in-a-row/ui/window.ui")]
private class GameWindow : Adw.ApplicationWindow
{
    [GtkChild] private unowned Adw.NavigationView navigation_view;
    [GtkChild] private unowned Gtk.Box game_box;
    [GtkChild] private unowned Gtk.Label status_label;
    [GtkChild] private unowned Gtk.MenuButton game_menu_button;
    [GtkChild] private unowned Gtk.Stack indicator_stack;
    [GtkChild] private unowned Gtk.DrawingArea indicator;
    [GtkChild] private unowned Gtk.Button new_game_button;
    [GtkChild] private unowned Gtk.Button new_game_icon_button;
    [GtkChild] private unowned Gtk.Button start_game_button;
    [GtkChild] private unowned Adw.ToggleGroup players_group;
    [GtkChild] private unowned Adw.ToggleGroup level_group;
    [GtkChild] private unowned Adw.ToggleGroup start_group;
    [GtkChild] private unowned Gtk.Box level_section;
    [GtkChild] private unowned Gtk.Box start_section;
    [GtkChild] private unowned Gtk.MenuButton main_menu_button;

    public GLib.Settings settings      { private get; construct; }
    public ThemeManager  theme_manager { private get; construct; }
    public GameBoardView board_view    { private get; construct; }

    private PlayerIndicator player_indicator;

    internal GameWindow (Gtk.Application application, GLib.Settings settings, ThemeManager theme_manager, GameBoardView board_view)
    {
        Object (application: application,
                settings: settings,
                theme_manager: theme_manager,
                board_view: board_view);
    }

    construct
    {
        game_box.append (board_view);
        player_indicator = new PlayerIndicator (indicator, theme_manager);

        /* first item of the first section of the main menu: the Appearance submenu */
        GLib.MenuModel main_menu = (!) main_menu_button.menu_model;
        GLib.MenuModel first_section = (!) main_menu.get_item_link (0, "section");
        var appearance_menu = (GLib.Menu) first_section.get_item_link (0, "submenu");
        string [] themes = ThemeManager.get_themes ();
        for (uint8 i = 0; i < themes.length; i++)
            appearance_menu.append (themes [i], @"app.theme-id($i)");

        /* window state */
        settings.bind ("window-width",     this, "default-width",  SettingsBindFlags.DEFAULT);
        settings.bind ("window-height",    this, "default-height", SettingsBindFlags.DEFAULT);
        settings.bind ("window-maximized", this, "maximized",      SettingsBindFlags.DEFAULT);

        /* new game page */
        settings.bind ("first-player", start_group, "active-name", SettingsBindFlags.DEFAULT);
        bind_int_setting ("num-players", players_group);
        bind_int_setting ("opponent",    level_group);
        settings.changed ["num-players"].connect (update_sensitivity);
        update_sensitivity ();

        navigation_view.notify ["visible-page"].connect (on_page_changed);
    }

    private void bind_int_setting (string key, Adw.ToggleGroup group)
    {
        group.active_name = settings.get_int (key).to_string ();
        settings.changed [key].connect (() => {
                string name = settings.get_int (key).to_string ();
                if (group.active_name != name)
                    group.active_name = name;
            });
        group.notify ["active-name"].connect (() => {
                string? name = group.active_name;
                if (name == null)
                    return;
                int val = int.parse ((!) name);
                if (settings.get_int (key) != val)
                    settings.set_int (key, val);
            });
    }

    private void update_sensitivity ()
    {
        bool solo = settings.get_int ("num-players") == 1;
        level_section.sensitive = solo;
        start_section.sensitive = solo;
    }

    /*\
    * * pages
    \*/

    internal bool game_page_visible
    {
        get
        {
            Adw.NavigationPage? page = navigation_view.visible_page;
            return page != null && ((!) page).tag == "game";
        }
    }

    internal void show_new_game_page ()
    {
        if (!game_page_visible)
            return;
        navigation_view.push_by_tag ("new-game");
    }

    internal void show_game_page ()
    {
        navigation_view.pop_to_tag ("game");
    }

    private void on_page_changed ()
    {
        if (game_page_visible)
            board_view.grab_focus ();
        else
            start_game_button.grab_focus ();
    }

    internal void focus_new_game_button ()
    {
        if (new_game_button.visible)
            new_game_button.grab_focus ();
        else
            new_game_icon_button.grab_focus ();
    }

    /*\
    * * game display
    \*/

    internal void set_status (string? message)
    {
        status_label.label = message ?? "";
    }

    internal void set_player (Player player)
    {
        player_indicator.set_player (player);
        indicator_stack.visible_child_name = player == Player.NOBODY ? "label" : "piece";
    }

    internal void toggle_game_menu ()
    {
        if (!game_page_visible)
            return;
        game_menu_button.active = !game_menu_button.active;
    }
}
