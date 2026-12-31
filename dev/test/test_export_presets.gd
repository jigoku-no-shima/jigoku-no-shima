extends GutTest

const PRESETS := "res://export_presets.cfg"

var _cfg := ConfigFile.new()


func before_all() -> void:
	assert_eq(_cfg.load(PRESETS), OK)


func _section(platform: String) -> String:
	for section in _cfg.get_sections():
		if not section.ends_with(".options") and _cfg.get_value(section, "platform", "") == platform:
			return section
	return ""


func test_project_version_is_1_0_1() -> void:
	assert_eq(ProjectSettings.get_setting("application/config/version"), "1.0.1")


func test_linux_preset_matches_windows_filters() -> void:
	var windows := _section("Windows Desktop")
	var linux := _section("Linux")
	assert_ne(windows, "", "Windows preset exists")
	assert_ne(linux, "", "Linux preset exists")
	if linux == "":
		return
	assert_eq(_cfg.get_value(linux, "name"), "Linux")
	assert_ne(_cfg.get_value(windows, "exclude_filter", ""), "")
	assert_eq(_cfg.get_value(linux, "exclude_filter"), _cfg.get_value(windows, "exclude_filter"))
	assert_eq(_cfg.get_value(linux, "include_filter"), _cfg.get_value(windows, "include_filter"))
	assert_eq(_cfg.get_value(linux + ".options", "binary_format/architecture"), "x86_64")


func test_mac_preset_is_kept() -> void:
	assert_ne(_section("macOS"), "")


func test_windows_metadata() -> void:
	var options := _section("Windows Desktop") + ".options"
	assert_eq(_cfg.get_value(options, "application/file_version"), "1.0.1.0")
	assert_eq(_cfg.get_value(options, "application/product_version"), "1.0.1.0")
	assert_eq(_cfg.get_value(options, "application/product_name"), "Jigoku No Shima")
	assert_eq(_cfg.get_value(options, "application/file_description"), "Jigoku No Shima")
	assert_eq(_cfg.get_value(options, "application/copyright"), "© 2026 Jigoku No Shima team")
	assert_false(_cfg.has_section_key(options, "application/icon"), "icon waits on the owner")
