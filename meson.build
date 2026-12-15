project('claude-four-in-a-row', 'c', 'vala',
    version: '4.0.0',
    license: 'GPL-3.0-or-later',
    meson_version: '>= 1.0.0'
)

application_id = 'io.github.sabriunal.claude-four-in-a-row'
resource_path  = '/io/github/sabriunal/claude-four-in-a-row'

gnome = import('gnome')
i18n  = import('i18n')

valac = meson.get_compiler('vala')

glib_dependency  = dependency('glib-2.0',     version: '>= 2.80.0')
gio_dependency   = dependency('gio-2.0',      version: '>= 2.80.0')
gtk_dependency   = dependency('gtk4',         version: '>= 4.18.0')
adw_dependency   = dependency('libadwaita-1', version: '>= 1.8.0')
rsvg_dependency  = dependency('librsvg-2.0',  version: '>= 2.52.0')

appstreamcli          = find_program('appstreamcli',          required: false)
desktop_file_validate = find_program('desktop-file-validate', required: false)
glib_compile_schemas  = find_program('glib-compile-schemas',  required: false)

localedir = get_option('prefix') / get_option('localedir')
datadir   = get_option('prefix') / get_option('datadir')
bindir    = get_option('prefix') / get_option('bindir')

conf = configuration_data()
conf.set_quoted('VERSION',         meson.project_version())
conf.set_quoted('GETTEXT_PACKAGE', meson.project_name())
conf.set_quoted('LOCALEDIR',       localedir)
conf.set_quoted('APP_ID',          application_id)
conf.set_quoted('RESOURCE_PATH',   resource_path)
configure_file(output: 'config.h', configuration: conf)

add_project_arguments('-DGETTEXT_PACKAGE="@0@"'.format(meson.project_name()), language: 'c')

subdir('data')
subdir('help')
subdir('po')
subdir('src')

gnome.post_install(
    glib_compile_schemas: true,
    gtk_update_icon_cache: true,
    update_desktop_database: true
)
