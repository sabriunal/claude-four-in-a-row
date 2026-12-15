# Tests
four_in_a_row_tests = executable(
    'four-in-a-row-tests',
    [
        'ai.vala',
        'player.vala',
        'test-ai.vala'
    ],
    dependencies: [
        gio_dependency,
        glib_dependency
    ]
)
test('four-in-a-row-tests',
    four_in_a_row_tests,
    timeout: 180)

# Application
sources = files(
    'ai.vala',
    'application.vala',
    'game-board-view.vala',
    'game-board.vala',
    'player-indicator.vala',
    'player.vala',
    'scorebox.vala',
    'theme.vala',
    'window.vala',
    'vapi/config.vapi'
)

executable(
    meson.project_name(),
    sources + resources,
    dependencies: [
        adw_dependency,
        gio_dependency,
        glib_dependency,
        gtk_dependency,
        rsvg_dependency,
        valac.find_library('posix')
    ],
    include_directories: include_directories('..'),
    vala_args: [
        '--target-glib', '2.80',
        '--enable-experimental-non-null'
    ],
    c_args: [
        '-w'
    ],
    install: true,
    install_dir: get_option('bindir')
)
