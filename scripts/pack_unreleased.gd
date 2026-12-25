extends SceneTree
## Packs the unreleased albums (list, manifests, thumbnails) into one small .pck that only
## Xcode's Run puts in the app. Used by scripts/export_ios_data.sh; the argument is the output.

const LIST := "res://assets/albums_unreleased.json"


var _done := false


## A script error ends _initialize early; without this Godot would then run forever.
func _process(_delta: float) -> bool:
	if not _done:
		printerr("Unreleased albums were not packed")
		quit(1)
	return true


func _initialize() -> void:
	var packer := PCKPacker.new()
	var bad := packer.pck_start(OS.get_cmdline_user_args()[0])
	bad |= packer.add_file(LIST, LIST)
	var albums: Array = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	for a in albums:
		var dir := "res://assets/packs/%s" % a["id"]
		bad |= packer.add_file(dir + "/pack_manifest.json", dir + "/pack_manifest.json")
		for c in DirAccess.get_directories_at(dir + "/canvases"):
			var imp := "%s/canvases/%s/thumb.webp.import" % [dir, c]
			var cfg := ConfigFile.new()
			bad |= cfg.load(imp)
			var tex := str(cfg.get_value("remap", "path", ""))
			bad |= packer.add_file(imp, imp)
			bad |= packer.add_file(tex, tex)
	bad |= packer.flush()
	print("Unreleased albums packed: %d" % albums.size())
	_done = true
	quit(1 if bad != OK else 0)
