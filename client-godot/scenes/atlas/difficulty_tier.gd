extends Control
## One place for how a painting's difficulty looks: 1, 2 or 3 brushstrokes with
## a colour per level, and the wood, silver or gold frame of a finished one.

const LABELS: Array[String] = ["Breeze", "Relaxing", "Masterpiece"]
# For dark caption bands, and for light paper surfaces.
const ON_DARK: Array[Color] = [Color("#B5D2A8"), Color("#A9C6E6"), Color("#E6AFCF")]
const ON_LIGHT: Array[Color] = [Color("#4F7345"), Color("#3E6590"), Color("#8E3F6E")]

const FRAMES: Array[Dictionary] = [
	{ # Warm oak
		"border": Color("#A5713F"), "mat": Color("#3B2614"), "width": 4,
		"light": Color(0.87, 0.68, 0.46, 0.80), "rich": Color(0.64, 0.42, 0.22, 0.95),
		"glow": Color(0.30, 0.19, 0.10, 0.26), "text": Color("#E9C79C"),
	},
	{ # Brushed silver
		"border": Color("#B4BBC4"), "mat": Color("#2C3138"), "width": 4,
		"light": Color(0.93, 0.95, 0.98, 0.80), "rich": Color(0.72, 0.76, 0.81, 0.95),
		"glow": Color(0.42, 0.47, 0.54, 0.36), "text": Color("#DDE3EA"),
	},
	{ # Gold
		"border": Color("#D8A94B"), "mat": Color("#3A2B16"), "width": 6,
		"light": Color(0.97, 0.87, 0.60, 0.85), "rich": Color(0.88, 0.68, 0.28, 0.96),
		"glow": Color(0.84, 0.65, 0.28, 0.50), "text": Color("#F5DC9B"),
	},
]

var tier := 0
var stroke_color := Color.WHITE


static func tier_of(item: Dictionary) -> int:
	var idx := LABELS.find(str(item.get("difficulty", item.get("badge", ""))).capitalize())
	return idx if idx >= 0 else 1


func _init(p_tier: int, on_dark: bool) -> void:
	name = "DifficultyPips"
	tier = clampi(p_tier, 0, 2)
	stroke_color = (ON_DARK if on_dark else ON_LIGHT)[tier]
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(23, 13)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	for i in range(3):
		var col := stroke_color if i <= tier else Color(stroke_color, 0.26)
		var x := 1.0 + i * 7.0
		# A slanted dab: fat where the brush lands, thin where it lifts.
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + 0.2, 11.6), Vector2(x, 9.2), Vector2(x + 3.4, 1.8), Vector2(x + 5.8, 0.8),
			Vector2(x + 5.9, 3.4), Vector2(x + 3.6, 10.2), Vector2(x + 2.0, 12.2),
		]), col)
