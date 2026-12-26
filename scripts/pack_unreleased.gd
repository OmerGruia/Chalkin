extends SceneTree
## Packs the unreleased albums (list, manifests, thumbnails) into one small .pck that only
## Xcode's Run puts in the app. Used by scripts/export_ios_data.sh; the argument is the output.

const LIST := "res://assets/albums_unreleased.json"


var _done := false
var _part := ""


## A script error ends _initialize early; without this Godot would then run forever.
func _process(_delta: float) -> bool:
	if not _done:
		printerr("Unreleased albums were not packed")
		DirAccess.remove_absolute(_part)
		quit(1)
	return true


func _initialize() -> void:
	# Written next to the old file, which is replaced only when everything went in.
	var out := OS.get_cmdline_user_args()[0]
	_part = out + ".part"
	var packer := PCKPacker.new()
	var bad := packer.pck_start(_part)
	bad |= packer.add_file(LIST, LIST)
	var albums: Array = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	for a in albums:
		var dir := "res://assets/packs/%s" % a["id"]
		bad |= packer.add_file(dir + "/pack_manifest.json", dir + "/pack_manifest.json")
		bad |= packer.add_file(dir + "/downloads.json", dir + "/downloads.json")
		var canvases := DirAccess.get_directories_at(dir + "/canvases")
		if canvases.size() != int(a["expected_count"]):
			printerr("%s has %d paintings, not %d" % [a["id"], canvases.size(), int(a["expected_count"])])
			bad = FAILED
		for c in canvases:
			var imp := "%s/canvases/%s/thumb.webp.import" % [dir, c]
			var cfg := ConfigFile.new()
			bad |= cfg.load(imp)
			var tex := str(cfg.get_value("remap", "path", ""))
			if not FileAccess.file_exists(tex):
				printerr("Not imported: %s" % imp)
				bad = FAILED
				continue
			bad |= packer.add_file(imp, imp)
			bad |= packer.add_file(tex, tex)
	bad |= packer.flush()
	packer = null
	if bad == OK:
		bad = DirAccess.rename_absolute(_part, out)
	if bad != OK:
		return # _process reports it
	print("Unreleased albums packed: %d" % albums.size())
	_done = true
	quit()
