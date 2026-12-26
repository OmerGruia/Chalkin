class_name FramedExport
## The picture a player saves or shares: the painting in its frame on a warm wall, 3:4
## (4:3 for a wide painting), with its name and a small "Chalkin".

const SIZE := Vector2i(2048, 2731)
const WIDE_SIZE := Vector2i(2731, 2048)
const WALL := Color("#EFE7D9")
const JPG_QUALITY := 0.92


## Writes the picture and returns its path, or "" when something went wrong.
static func save(host: Node, canvas_id: String, title: String, tier: int, art: Image) -> String:
	var safe_id := canvas_id.validate_filename()
	if safe_id.is_empty() or art == null or art.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://exports"))
	var out: Image = null
	if DisplayServer.get_name() != "headless" and host.is_inside_tree():
		out = await _render(host, title, tier, art)
	if out == null or out.is_empty():
		out = _plain(art)
	var path := "user://exports/%s_framed.jpg" % safe_id
	return path if out.save_jpg(path, JPG_QUALITY) == OK else ""


static func size_for(art_w: int, art_h: int) -> Vector2i:
	return WIDE_SIZE if art_w > art_h else SIZE


static func _render(host: Node, title: String, tier: int, art: Image) -> Image:
	var vp := SubViewport.new()
	vp.size = size_for(art.get_width(), art.get_height())
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.disable_3d = true
	host.add_child(vp)
	vp.add_child(make_scene(title, tier, ImageTexture.create_from_image(art)))
	for i in range(3):
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image() if is_instance_valid(vp) else null
	if is_instance_valid(vp):
		vp.queue_free()
	if img != null and img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	return img


static func make_scene(title: String, tier: int, tex: Texture2D) -> Control:
	var full := Vector2(size_for(tex.get_width(), tex.get_height()))
	var page := Control.new()
	page.size = full
	var wall := TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([WALL.lightened(0.35), WALL, WALL.darkened(0.07)])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.42, 0.36)
	gt.fill_to = Vector2(1.1, 1.05)
	gt.width = 256
	gt.height = 256
	wall.texture = gt
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.size = full
	page.add_child(wall)

	var framed := FramedArt.new(tier)
	framed.set_art(tex)
	var room := Vector2(full.x * (0.80 if full.x < full.y else 0.88), full.y * 0.795)
	var w := minf(room.x, FramedArt.width_for(room.y, framed.art_aspect))
	framed.size = Vector2(w, FramedArt.height_for(w, framed.art_aspect))
	framed.position = Vector2((full.x - w) * 0.5, full.y * 0.065 + (room.y - framed.size.y) * 0.5)
	page.add_child(framed)

	var name_l := Label.new()
	name_l.text = title
	UITheme.apply_serif_title(name_l, UITheme.fit_serif_size(title, full.x * 0.84, [84, 74, 64, 54]))
	name_l.add_theme_color_override("font_color", Color("#3A2E24"))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.position = Vector2(0.0, full.y * 0.888)
	name_l.size = Vector2(full.x, 110)
	page.add_child(name_l)
	var mark := Label.new()
	mark.text = "Chalkin"
	UITheme.apply_serif_title(mark, 40)
	mark.add_theme_color_override("font_color", Color("#8C7B68"))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.position = Vector2(0.0, full.y * 0.943)
	mark.size = Vector2(full.x, 60)
	page.add_child(mark)
	return page


## Without a screen to draw on: the painting on a plain mat, same size and shape.
static func _plain(art: Image) -> Image:
	var src := art.duplicate() as Image
	if src.is_compressed() and src.decompress() != OK:
		return null
	if src.get_format() != Image.FORMAT_RGB8:
		src.convert(Image.FORMAT_RGB8)
	var page := size_for(src.get_width(), src.get_height())
	var room := Vector2(page) * 0.8
	var k := minf(room.x / src.get_width(), room.y / src.get_height())
	src.resize(maxi(1, int(src.get_width() * k)), maxi(1, int(src.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	var out := Image.create_empty(page.x, page.y, false, Image.FORMAT_RGB8)
	out.fill(WALL)
	out.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), (page - src.get_size()) / 2)
	return out


## The full-size finished picture for a painting, or null.
static func load_art(item: Dictionary) -> Image:
	var tex := full_texture(item)
	var img := tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		return null
	img = img.duplicate() as Image
	if img.is_compressed() and img.decompress() != OK:
		return null
	img.clear_mipmaps()
	return img


static func full_art_path(item: Dictionary) -> String:
	var dir := str(item.get("dir", ""))
	for ext in ["webp", "png", "jpg"]:
		var p := "%s/art_color.%s" % [dir, ext]
		# Paid art is kept raw (not imported), so a res:// file may exist only as a file.
		if (p.begins_with("res://") and ResourceLoader.exists(p)) or FileAccess.file_exists(p):
			return p
	return ""


static func full_texture(item: Dictionary) -> Texture2D:
	var p := full_art_path(item)
	if p.is_empty():
		p = "user://thumbs/%s.png" % str(item.get("id", "")).validate_filename()
		if not FileAccess.file_exists(p):
			p = str(item.get("thumb_path", ""))
	if AssetCache.is_imported(p):
		return ResourceLoader.load(p) as Texture2D
	var img := _decode(p)
	return ImageTexture.create_from_image(img) if img != null else null


## From bytes, because Image.load_from_file cannot read a res:// file inside the app.
static func _decode(path: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	if bytes.is_empty():
		return null
	var img := Image.new()
	var err := OK
	match path.get_extension().to_lower():
		"webp":
			err = img.load_webp_from_buffer(bytes)
		"jpg", "jpeg":
			err = img.load_jpg_from_buffer(bytes)
		_:
			err = img.load_png_from_buffer(bytes)
	return img if err == OK and not img.is_empty() else null
