extends RefCounted
## Soft shapes for the canvas particles. An untextured CPUParticles2D draws hard
## squares, so every burst takes its texture (and pt-based sizes) from here.

const TEX_PX := 32
const PETALS := 3

static var _drop: ImageTexture = null
static var _petals: Array[ImageTexture] = []


## Round paint droplet with a feathered edge.
static func drop_texture() -> Texture2D:
	if _drop == null:
		_drop = _bake(func(p: Vector2) -> float: return 1.0 - smoothstep(0.62, 0.98, p.length()))
	return _drop


## Three paper flecks: a petal, a leaf and a torn round scrap.
static func petal_texture(kind: int) -> Texture2D:
	if _petals.is_empty():
		_petals.append(_bake(func(p: Vector2) -> float:
			var w := 0.62 * sqrt(maxf(0.0, 1.0 - p.y * p.y)) * (0.72 + 0.28 * p.y)
			return 1.0 - smoothstep(w - 0.10, w + 0.02, absf(p.x))))
		_petals.append(_bake(func(p: Vector2) -> float:
			var w := 0.42 * (1.0 - p.y * p.y)
			return 1.0 - smoothstep(w - 0.10, w + 0.02, absf(p.x))))
		_petals.append(_bake(func(p: Vector2) -> float:
			var r := 0.66 + 0.09 * sin(p.angle() * 3.0 + 0.6) + 0.06 * sin(p.angle() * 5.0)
			return 1.0 - smoothstep(r - 0.10, r + 0.02, p.length())))
	return _petals[posmod(kind, PETALS)]


## Gives `p` a texture and sizes it in points (`k` converts points to local units).
static func style(p: CPUParticles2D, tex: Texture2D, min_pt: float, max_pt: float, k: float = 1.0) -> void:
	p.texture = tex
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	p.scale_amount_min = min_pt * k / float(TEX_PX)
	p.scale_amount_max = max_pt * k / float(TEX_PX)


## Smallest particle in local units, for tests.
static func min_size(p: CPUParticles2D) -> float:
	return p.scale_amount_min * float(p.texture.get_width() if p.texture != null else 1)


static func _bake(alpha_at: Callable) -> ImageTexture:
	var img := Image.create_empty(TEX_PX, TEX_PX, false, Image.FORMAT_RGBA8)
	for y in range(TEX_PX):
		for x in range(TEX_PX):
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / (float(TEX_PX) * 0.5) - Vector2.ONE
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha_at.call(p), 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
