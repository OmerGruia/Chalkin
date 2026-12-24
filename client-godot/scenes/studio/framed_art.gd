class_name FramedArt extends Control
## A finished painting in its frame: oak, silver or gold moulding, a cream mat and the
## picture. The same drawing hangs on the My Studio wall, opens large, and is saved.

const FRAME_SHARE := 0.052 # of the full width
const MAT_SHARE := 0.058

## outer edge, face, inner edge and highlight of each moulding
const WOODS: Array[Dictionary] = [
	{"outer": Color("#6E4524"), "face": Color("#B07B45"), "inner": Color("#8A5A30"), "shine": Color("#D6A873"), "line": Color("#5A3719")},
	{"outer": Color("#777F89"), "face": Color("#C6CCD4"), "inner": Color("#969EA8"), "shine": Color("#F2F5F8"), "line": Color("#646B75")},
	{"outer": Color("#94692A"), "face": Color("#DDB153"), "inner": Color("#B08234"), "shine": Color("#FBE7A8"), "line": Color("#7C5620")},
]

var tier := 1
var art_aspect := 0.75 # width / height
var _art: TextureRect
var _shadow := true


func _init(p_tier: int = 1, with_shadow: bool = true) -> void:
	tier = clampi(p_tier, 0, 2)
	_shadow = with_shadow
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art = TextureRect.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_art)
	resized.connect(_place)
	ready.connect(_place)


func set_art(tex: Texture2D) -> void:
	_art.texture = tex
	if tex != null and tex.get_height() > 0:
		art_aspect = float(tex.get_width()) / float(tex.get_height())
	_place()
	queue_redraw()


func get_art() -> Texture2D:
	return _art.texture


## Height of the whole framed picture at this width.
static func height_for(width: float, aspect: float) -> float:
	var edge := width * (FRAME_SHARE + MAT_SHARE)
	return (width - 2.0 * edge) / maxf(aspect, 0.1) + 2.0 * edge


static func width_for(height: float, aspect: float) -> float:
	var k := 2.0 * (FRAME_SHARE + MAT_SHARE)
	return height / ((1.0 - k) / maxf(aspect, 0.1) + k)


func _place() -> void:
	var edge := size.x * (FRAME_SHARE + MAT_SHARE)
	_art.position = Vector2(edge, edge)
	_art.size = (size - Vector2(edge, edge) * 2.0).max(Vector2.ZERO)


func _draw() -> void:
	if size.x < 16.0 or size.y < 16.0:
		return
	var full := Rect2(Vector2.ZERO, size)
	var w := size.x * FRAME_SHARE
	var px := maxf(1.0, size.x / 340.0)
	if _shadow:
		for i in range(5):
			var g := px * (1.0 + i * 1.7)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.16, 0.10, 0.05, 0.055)
			sb.set_corner_radius_all(int(g + 2.0))
			draw_style_box(sb, Rect2(full.position + Vector2(0, px * 3.0), full.size).grow(g))
	_draw_moulding(full, w, px)
	# Mat, with the cut edge around the picture.
	var mat := full.grow(-w)
	draw_rect(mat, Color("#FBF7EE"))
	# The frame throws a little shade on the mat.
	for i in range(4):
		draw_rect(mat.grow(-px * (0.5 + i)), Color(0.25, 0.17, 0.10, 0.13 - 0.03 * i), false, px)
	var hole := mat.grow(-size.x * MAT_SHARE)
	draw_rect(hole.grow(px * 2.0), Color("#E2D6C2"))
	draw_rect(hole.grow(px * 0.8), Color("#C9BBA3"))


func _draw_moulding(r: Rect2, w: float, px: float) -> void:
	var look := WOODS[tier]
	var o := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var at := func(share: float) -> Array:
		var q := r.grow(-w * share)
		return [q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]
	# Light comes from the top left: top and left sides are lighter than right and bottom.
	var lift := [0.10, -0.10, -0.16, 0.04]
	var bands := [[0.0, 0.16, "outer", "shine"], [0.16, 0.46, "shine", "face"], [0.46, 0.80, "face", "inner"], [0.80, 1.0, "inner", "shine"]]
	for band: Array in bands:
		var a: Array = at.call(band[0])
		var b: Array = at.call(band[1])
		for side in range(4):
			var n := (side + 1) % 4
			var c0 := _lit(look[band[2]], lift[side])
			var c1 := _lit(look[band[3]], lift[side])
			draw_polygon(PackedVector2Array([a[side], a[n], b[n], b[side]]), PackedColorArray([c0, c0, c1, c1]))
	if tier == 0:
		_draw_grain(r, w, px)
	for side in range(4):
		draw_line(o[side], (at.call(1.0) as Array)[side], Color(look["line"], 0.45), px * 0.8, true)
	draw_rect(r.grow(-px * 0.5), Color(look["line"], 0.8), false, px)
	draw_rect(r.grow(-w * 0.80), Color(look["line"], 0.5), false, px * 0.8)
	if tier == 2:
		draw_rect(r.grow(-w * 0.30), Color(look["shine"], 0.8), false, px * 0.8)


static func _lit(c: Color, amount: float) -> Color:
	return c.lightened(amount) if amount > 0.0 else c.darkened(-amount)


## A few long, thin strokes along each side of the oak.
func _draw_grain(r: Rect2, w: float, px: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var dark := Color("#6E4524", 0.30)
	for side in range(4):
		var along := r.size.x if side % 2 == 0 else r.size.y
		for i in range(7):
			var off := w * rng.randf_range(0.2, 0.76)
			var from := along * rng.randf_range(0.02, 0.75)
			var to := minf(along - off, from + along * rng.randf_range(0.10, 0.34))
			from = maxf(from, off)
			if to <= from:
				continue
			var p0: Vector2
			var p1: Vector2
			match side:
				0:
					p0 = r.position + Vector2(from, off)
					p1 = r.position + Vector2(to, off)
				2:
					p0 = r.position + Vector2(from, r.size.y - off)
					p1 = r.position + Vector2(to, r.size.y - off)
				1:
					p0 = r.position + Vector2(r.size.x - off, from)
					p1 = r.position + Vector2(r.size.x - off, to)
				_:
					p0 = r.position + Vector2(off, from)
					p1 = r.position + Vector2(off, to)
			draw_line(p0, p1, dark, px * rng.randf_range(0.5, 0.9), true)
