# D-Bus activation
service_conf = configuration_data()
service_conf.set('bindir', bindir)
configure_file(
    input: application_id + '.service.in',
    output: application_id + '.service',
    install: true,
    install_dir: datadir / 'dbus-1' / 'services',
    configuration: service_conf
)

# Desktop file
desktop_file = i18n.merge_file(
    input: application_id + '.desktop.in',
    output: application_id + '.desktop',
    po_dir: meson.project_source_root() / 'po',
    type: 'desktop',
    install: true,
    install_dir: get_option('datadir') / 'applications'
)
if desktop_file_validate.found()
    test('validate-desktop', desktop_file_validate, args: [desktop_file.full_path()])
endif

# Metainfo file
metainfo_file = i18n.merge_file(
    input: application_id + '.metainfo.xml.in',
    output: application_id + '.metainfo.xml',
    po_dir: meson.project_source_root() / 'po',
    install: true,
    install_dir: get_option('datadir') / 'metainfo'
)
if appstreamcli.found()
    test('validate-metainfo', appstreamcli,
         args: ['validate', '--no-net', '--explain', metainfo_file.full_path()])
endif

# GSettings schema
install_data(application_id + '.gschema.xml',
             install_dir: get_option('datadir') / 'glib-2.0' / 'schemas')
if glib_compile_schemas.found()
    test('validate-schema', glib_compile_schemas,
         args: ['--strict', '--dry-run', meson.current_source_dir()])
endif

# Man page
install_man(meson.project_name() + '.6')

# Icons
install_data('icons/' + application_id + '.svg',
             install_dir: get_option('datadir') / 'icons' / 'hicolor' / 'scalable' / 'apps')
install_data('icons/' + application_id + '-symbolic.svg',
             install_dir: get_option('datadir') / 'icons' / 'hicolor' / 'symbolic' / 'apps')

# Resources
resources = gnome.compile_resources(
    'claude-four-in-a-row-resources',
    'claude-four-in-a-row.gresource.xml',
    c_name: 'four_in_a_row'
)
