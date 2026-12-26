class_name VideoFilm extends RefCounted
## The seven-second film behind the Video button: the strokes in the order they were
## painted, the artwork appearing as the player saw it, a hold, then an end card.
## The pictures go to a folder with a frames.txt list; native joins them and adds the
## music (assets/video/finish_music.m4a, made by scripts/build_video_music.py to these times).

const WIDTH := 1080 # the shorter side of a wide painting
const FPS := 30
const PAINT_FRAMES := 96
const PAINT_HOLD := 6
const REVEAL_FRAMES := 36
const END_HOLD := 24
const CARD_FADE := 12
const CARD_HOLD := 36
const TOTAL := PAINT_FRAMES + PAINT_HOLD + REVEAL_FRAMES + END_HOLD + CARD_FADE + CARD_HOLD
const MUSIC := "res://assets/video/finish_music.m4a"
## Pictures being packed at once: each one waiting holds about 5 MB.
const MAX_PENDING := 6

var _dir := ""
var _list: PackedStringArray = []
var _pending: Array[int] = []


## Plays `fills` ({"r": region, "hex": colour or null}) on copies of the canvas material and
## colour table, so the canvas on screen does not change. `progress` gets 0 to 1.
func write_gpu(host: Node, dir: String, tex: Texture2D, src_mat: ShaderMaterial, src_lut: Image, fills: Array[Dictionary], reveal: bool, progress: Callable) -> bool:
	if DisplayServer.get_name() == "headless" or tex == null or src_mat == null or fills.is_empty():
		return false
	_dir = dir
	var lut := Image.create_empty(src_lut.get_width(), src_lut.get_height(), false, src_lut.get_format())
	lut.fill(Color(0, 0, 0, 0))
	var lut_tex := ImageTexture.create_from_image(lut)
	var mat := src_mat.duplicate() as ShaderMaterial
	mat.set_shader_parameter("lut_color_tex", lut_tex)
	for off in ["selected_palette_idx", "swatch_flash_palette_idx"]:
		mat.set_shader_parameter(off, -1)
	for off in ["hovered_region_id", "hint_region_id", "outline_region_id", "fading_region_id", "active_bloom_count"]:
		mat.set_shader_parameter(off, 0)
	for off in ["swatch_flash_intensity", "living_breath", "reveal_progress"]:
		mat.set_shader_parameter(off, 0.0)

	var full := size_for(tex.get_size())
	var vp := SubViewport.new()
	vp.size = Vector2i(full)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.material = mat
	spr.scale = full / tex.get_size()
	vp.add_child(spr)
	var card := make_end_card(full)
	card.modulate.a = 0.0
	vp.add_child(card)
	host.add_child(vp)

	var ok := true
	var applied := 0
	var shown := -1
	for f in range(PAINT_FRAMES + REVEAL_FRAMES + CARD_FADE):
		var hold := 1
		if f < PAINT_FRAMES:
			var target := int(round(float(f) / float(PAINT_FRAMES - 1) * float(fills.size())))
			while applied < target:
				_apply_fill(lut, fills[applied])
				applied += 1
			if f == PAINT_FRAMES - 1:
				hold += PAINT_HOLD + (0 if reveal else REVEAL_FRAMES)
			elif target == shown:
				_repeat_last()
				continue
			shown = target
			lut_tex.update(lut)
		elif f < PAINT_FRAMES + REVEAL_FRAMES:
			if not reveal:
				continue
			mat.set_shader_parameter("reveal_progress", smoothstep(0.0, 1.0, float(f - PAINT_FRAMES + 1) / float(REVEAL_FRAMES)))
			if f == PAINT_FRAMES + REVEAL_FRAMES - 1:
				hold += END_HOLD
		else:
			card.modulate.a = smoothstep(0.0, 1.0, float(f - PAINT_FRAMES - REVEAL_FRAMES + 1) / float(CARD_FADE))
			if f == PAINT_FRAMES + REVEAL_FRAMES + CARD_FADE - 1:
				hold += CARD_HOLD
		progress.call(float(f + 1) / float(PAINT_FRAMES + REVEAL_FRAMES + CARD_FADE))
		await host.get_tree().process_frame
		if is_instance_valid(host) and host.is_inside_tree():
			await RenderingServer.frame_post_draw
		if not is_instance_valid(host) or not host.is_inside_tree():
			ok = false
			break
		var img := vp.get_texture().get_image()
		if img == null or img.is_empty():
			ok = false
			break
		_add(img, hold)
	if is_instance_valid(vp):
		vp.queue_free()
	_finish_saves()
	return ok and _write_list()


## The video's size for a picture of this shape: 1080 on the shorter side of a wide one,
## 1080 across otherwise, both even as the encoder needs.
static func size_for(pic: Vector2) -> Vector2:
	if pic.x > pic.y:
		return Vector2(roundi(WIDTH * pic.x / maxf(pic.y, 1.0) * 0.5) * 2, WIDTH)
	return Vector2(WIDTH, roundi(WIDTH * pic.y / maxf(pic.x, 1.0) * 0.5) * 2)


static func _apply_fill(lut: Image, fill: Dictionary) -> void:
	var rid := int(fill["r"])
	if rid < 0 or rid >= 65536:
		return
	var hex: Variant = fill["hex"]
	var c := Color(0, 0, 0, 0) if hex == null else Color.from_string(str(hex), Color(0, 0, 0, 0))
	lut.set_pixel(rid & 0xFF, rid >> 8, Color(c.r, c.g, c.b, 1.0 / 255.0) if c.a > 0.0 else c)


## Paper, the logo and "Painted in Chalkin".
static func make_end_card(full: Vector2) -> Control:
	var unit := minf(full.x, full.y) # so the words fit a wide video too
	var card := Control.new()
	card.size = full
	var paper := ColorRect.new()
	paper.color = Color("#F5F0E4")
	paper.size = full
	card.add_child(paper)
	var line := Label.new()
	line.text = "Painted in"
	line.add_theme_font_size_override("font_size", int(unit * 0.042))
	line.add_theme_color_override("font_color", Color("#7A6A58"))
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.size = Vector2(full.x, unit * 0.07)
	line.position = Vector2(0.0, full.y * 0.5 - unit * 0.13)
	card.add_child(line)
	var name_l := Label.new()
	name_l.text = "Chalkin"
	UITheme.apply_serif_title(name_l, int(unit * 0.13))
	name_l.add_theme_color_override("font_color", Color("#2E2620"))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.size = Vector2(full.x, unit * 0.18)
	name_l.position = Vector2(0.0, full.y * 0.5 - unit * 0.07)
	card.add_child(name_l)
	return card


func _add(img: Image, hold: int) -> void:
	var name := "f%03d.jpg" % _list.size()
	_list.append("%s %d" % [name, hold])
	if _pending.size() >= MAX_PENDING:
		WorkerThreadPool.wait_for_task_completion(_pending.pop_front())
	_pending.append(WorkerThreadPool.add_task(_save.bind(img, "%s/%s" % [_dir, name])))


## Nothing new was painted in this step: the picture before it stays a little longer.
func _repeat_last() -> void:
	if _list.is_empty():
		return
	var parts := _list[-1].split(" ")
	_list[-1] = "%s %d" % [parts[0], int(parts[1]) + 1]


# Packing takes a while, so it runs off the main thread.
static func _save(img: Image, path: String) -> void:
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(path, 0.94)


func _finish_saves() -> void:
	for id in _pending:
		WorkerThreadPool.wait_for_task_completion(id)
	_pending.clear()


func _write_list() -> bool:
	var f := FileAccess.open("%s/frames.txt" % _dir, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("\n".join(_list) + "\n")
	f.close()
	return FileAccess.file_exists("%s/%s" % [_dir, _list[-1].get_slice(" ", 0)])


## Native reads real files only, so the track is copied out of the app's data.
static func music_file() -> String:
	var out := "user://exports/finish_music.m4a"
	var bytes := FileAccess.get_file_as_bytes(MUSIC)
	if bytes.is_empty():
		return ""
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(bytes)
	return out
