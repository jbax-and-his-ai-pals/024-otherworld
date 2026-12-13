extends Node

var data_dir: String = ""
var hub_state_path: String = ""
var manifest_path: String = ""
var outbox_dir: String = ""
var inbox_dir: String = ""
var archive_dir: String = ""


func _ready() -> void:
	configure_paths()
	ensure_directories()
	ensure_default_manifest()


func configure_paths(override_home: String = "") -> void:
	if not override_home.is_empty():
		data_dir = override_home
	else:
		data_dir = resolve_cozy_os_home()

	hub_state_path = data_dir.path_join("hub_state.json")
	manifest_path = data_dir.path_join("manifest.json")
	outbox_dir = data_dir.path_join("outbox")
	inbox_dir = data_dir.path_join("inbox")
	archive_dir = data_dir.path_join("archive")


static func resolve_cozy_os_home() -> String:
	var env_home := OS.get_environment("COZY_OS_HOME").strip_edges()
	if not env_home.is_empty():
		return env_home

	var os_name := OS.get_name()
	if os_name == "Windows":
		var local_app := OS.get_environment("LOCALAPPDATA").strip_edges()
		if not local_app.is_empty():
			return local_app.path_join("cozy_os")
		var user_profile := OS.get_environment("USERPROFILE").strip_edges()
		if not user_profile.is_empty():
			return user_profile.path_join(".local/share/cozy_os")

	var xdg := OS.get_environment("XDG_DATA_HOME").strip_edges()
	if not xdg.is_empty():
		return xdg.path_join("cozy_os")

	var home := OS.get_environment("HOME").strip_edges()
	if not home.is_empty():
		return home.path_join(".local/share/cozy_os")

	return ProjectSettings.globalize_path("user://cozy_os")


func ensure_directories() -> void:
	for dir_path in [data_dir, outbox_dir, inbox_dir, archive_dir]:
		DirAccess.make_dir_recursive_absolute(dir_path)


func ensure_default_manifest(force_overwrite: bool = false) -> void:
	if not force_overwrite and FileAccess.file_exists(manifest_path):
		return

	var repo_root := ProjectSettings.globalize_path("res://..").simplify_path()
	var py_exe := "python" if OS.get_name() == "Windows" else "python3"
	var math_script := repo_root.path_join("spokes/math_forge/main.py")
	var ref_script := repo_root.path_join("spokes/reference_cli/main.py")

	var manifest := {
		"protocol_version": "1.0",
		"spokes": [
			{
				"spoke_id": "math_forge",
				"display_name": "Arithmancy / Math Forge",
				"description": "Mental math, algebraic rune equations, and speed drills.",
				"launch_cmd": [py_exe, math_script],
				"supported_hooks": ["mental_math", "algebra_forge", "speed_drill"],
				"skill_domain": "math",
				"enabled_by_default": true
			},
			{
				"spoke_id": "reference_cli",
				"display_name": "Reference CLI Spoke",
				"description": "Minimal terminal verifier for Cozy OS IPC.",
				"launch_cmd": [py_exe, ref_script],
				"supported_hooks": ["habit_check"],
				"skill_domain": "general",
				"enabled_by_default": true
			}
		]
	}
	write_json_atomic(manifest_path, manifest)


func write_json_atomic(path: String, data: Variant) -> int:
	var parent_dir := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(parent_dir)

	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()

	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	file.close()

	return DirAccess.rename_absolute(tmp_path, path)


func read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return null
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		push_warning("Failed to parse JSON at %s: %s" % [path, json.get_error_message()])
		return null
	return json.data
