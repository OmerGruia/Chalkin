class_name ListEdges extends Control
## Fades a list out at the top, under the header, and at the bottom, under the tab bar.
## It paints the page's own background over the list with a soft edge, so it costs no
## extra render pass and never shows a seam.

const TOP_FADE := 16.0

var _list: ScrollContainer = null
var _source: ShaderMaterial = null
var _top: Control = null
var _bottom: Control = null
var _top_mat: ShaderMaterial = null
var _bottom_mat: ShaderMaterial = null
var _last := Vector4(-1, -1, -1, -1)
## How much of the bottom of the screen fades. 0 leaves the bottom alone.
var bottom_fade := 0.0


static func attach(host: Control, list: ScrollContainer, background: ShaderMaterial, after: Node) -> ListEdges:
	var e := ListEdges.new()
	e.name = "ListEdges"
	e._list = list
	e._source = background
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(e)
	host.move_child(e, after.get_index() + 1)
	e.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return e


func _ready() -> void:
	_top_mat = _source.duplicate() as ShaderMaterial
	_bottom_mat = _source.duplicate() as ShaderMaterial
	_top = _strip(_top_mat)
	_bottom = _strip(_bottom_mat)


func _strip(mat: ShaderMaterial) -> Control:
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	var page := ColorRect.new()
	page.name = "Page"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.material = mat
	clip.add_child(page)
	return clip


## Call after the page background changes.
func sync_look() -> void:
	for key in ["paper_grain_tex", "base_rgb", "sun_rgb", "shadow_rgb", "caustic_strength", "vignette_strength", "reduced_motion", "paper_scale"]:
		var v: Variant = _source.get_shader_parameter(key)
		if v != null:
			_top_mat.set_shader_parameter(key, v)
			_bottom_mat.set_shader_parameter(key, v)


func _process(_delta: float) -> void:
	var on := _list.is_visible_in_tree()
	var r := _list.get_global_rect()
	var gone := clampf(float(_list.get_v_scroll_bar().value) / TOP_FADE, 0.0, 1.0)
	var now := Vector4(r.position.y, size.y, bottom_fade, gone if on else -1.0)
	if now == _last:
		return
	_last = now
	_top.visible = on and gone > 0.0
	_bottom.visible = on and bottom_fade > 0.0
	_place(_top, _top_mat, r.position.y, TOP_FADE, r.position.y + TOP_FADE, r.position.y)
	_top.modulate.a = 1.0
	_top_mat.set_shader_parameter("edge_alpha", gone)
	_place(_bottom, _bottom_mat, size.y - bottom_fade, bottom_fade, size.y - bottom_fade, size.y - bottom_fade * 0.25)


func _place(strip: Control, mat: ShaderMaterial, y: float, h: float, clear_y: float, solid_y: float) -> void:
	strip.position = Vector2(0.0, y)
	strip.size = Vector2(size.x, h)
	var page := strip.get_node("Page") as Control
	page.position = Vector2(0.0, -y)
	page.size = size
	mat.set_shader_parameter("edge", Vector2(clear_y, solid_y) / maxf(1.0, size.y))
