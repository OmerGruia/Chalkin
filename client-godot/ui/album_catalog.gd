class_name AlbumCatalog
extends RefCounted

## Albums added after launch, written by scripts/new_album.py: released ones in assets/albums.json,
## the others in assets/albums_unreleased.json. Only an install made with Xcode's Run has those:
## they are in Unreleased.pck, which an App Store archive leaves out.

const PATH := "res://assets/albums.json"
const UNRELEASED_PATH := "res://assets/albums_unreleased.json"
const THIS_WEEK_DAYS := 7
const NEW_DAYS := 28

static var _albums: Array[Dictionary] = []
static var _loaded := false
## Tests set this: 1 shows unreleased albums, 0 hides them.
static var preview_override := -1
static var _preview := -1


static func all() -> Array[Dictionary]:
	if not _loaded:
		_loaded = true
		if OS.get_name() == "iOS" and is_preview_install():
			ProjectSettings.load_resource_pack(_unreleased_pck())
		for path in [PATH, UNRELEASED_PATH]:
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
			if typeof(parsed) != TYPE_ARRAY:
				continue
			for a in parsed:
				if typeof(a) == TYPE_DICTIONARY and not str(a.get("id", "")).is_empty():
					_albums.append(a)
	return _albums


## Newest first; unreleased ones, when shown, before all others.
static func visible() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in all():
		if is_preview_install() or not str(a.get("released_on", "")).is_empty():
			out.append(a)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _sort_key(a) > _sort_key(b))
	return out


static func _sort_key(a: Dictionary) -> String:
	var day := str(a.get("released_on", ""))
	return "9999" if day.is_empty() else day


## True for an unreleased album in an install that shows it. Never true in the App Store.
static func is_upcoming(pack_id_or_sku: String) -> bool:
	if pack_id_or_sku.is_empty() or not is_preview_install():
		return false
	for a in all():
		if str(a.get("released_on", "")).is_empty() and (a["id"] == pack_id_or_sku or a["iap_sku"] == pack_id_or_sku):
			return true
	return false


static func _unreleased_pck() -> String:
	return OS.get_executable_path().get_base_dir().path_join("Unreleased.pck")


static func is_preview_install() -> bool:
	if preview_override >= 0:
		return preview_override == 1
	if _preview < 0:
		if OS.get_name() == "iOS":
			# Apple removes the provisioning profile from store installs, so even a build that
			# carried the file by mistake would not show or unlock these albums there.
			var dir := OS.get_executable_path().get_base_dir()
			_preview = int(FileAccess.file_exists(_unreleased_pck()) and FileAccess.file_exists(dir.path_join("embedded.mobileprovision")))
		else:
			_preview = int(OS.has_feature("editor") and DisplayServer.get_name() != "headless")
	return _preview == 1


## "New this week", "New" or "" for a pack on this day (today when empty).
static func badge(pack: Dictionary, today: String = "") -> String:
	if not pack.has("released_on"):
		return ""
	var day := str(pack["released_on"])
	if day.is_empty():
		return "New this week"
	if today.is_empty():
		today = Time.get_date_string_from_system()
	var age := (Time.get_unix_time_from_datetime_string(today) - Time.get_unix_time_from_datetime_string(day)) / 86400
	return "New this week" if age < THIS_WEEK_DAYS else "New" if age < NEW_DAYS else ""


static func make_badge(text: String) -> Control:
	var pill := PanelContainer.new()
	pill.name = "NewAlbumBadge"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#8A3324")
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = text
	l.add_theme_font_override("font", UITheme.get_sans_semibold_font())
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color("#FFF6E8"))
	pill.add_child(l)
	return pill
