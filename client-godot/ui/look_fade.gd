class_name LookFade extends RefCounted
## Covers a sudden change of the whole look (Night Mode) with a picture of the old one
## that fades away. Call cover() just before the change.

const FADE_SEC := 0.3


static func cover(node: Node) -> void:
	if DisplayServer.get_name() == "headless" or not node.is_inside_tree():
		return
	var tree := node.get_tree()
	var old := tree.root.get_node_or_null("LookFade")
	if old != null:
		old.free()
	var img := tree.root.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var layer := CanvasLayer.new()
	layer.name = "LookFade"
	layer.layer = 125
	var pic := TextureRect.new()
	pic.texture = ImageTexture.create_from_image(img)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(pic)
	tree.root.add_child(layer)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	FramePacer.hold(FADE_SEC + 0.1)
	var tw := layer.create_tween()
	tw.tween_property(pic, "modulate:a", 0.0, 0.12 if GameState.reduced_motion else FADE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(layer.queue_free)
