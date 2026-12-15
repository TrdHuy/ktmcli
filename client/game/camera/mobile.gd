extends Node

# Place the world under this layer. Switching quality redirects the canvas,
# preserving nodes, input coordinates and the independent HUD layer.
class SceneLayer extends CanvasLayer:
	func _exit_tree():
		if custom_viewport and custom_viewport!=get_viewport():
			custom_viewport = get_viewport()

var world := SceneLayer.new()
var output:TextureRect
var buffers := []
var extent := Vector2i.ZERO
var logical := Vector2.ZERO

func _ready():
	world.layer = 0
	add_child(world)

static func sizes(pixels:Vector2i) -> Array:
	var quarter := Vector2i(Vector2(pixels)*0.25).max(Vector2i.ONE)
	var eighth := Vector2i(Vector2(pixels)*0.125).max(Vector2i.ONE)
	return [pixels,quarter,eighth,quarter]

func sheet(source:SubViewport,shader:Shader) -> TextureRect:
	var rect := TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	rect.texture = source.get_texture()
	var material := ShaderMaterial.new()
	material.shader = shader
	rect.material = material
	return rect

func build():
	# Nested viewports render deepest first, so the composite sees this frame.
	for i in 4:
		var target := SubViewport.new()
		target.disable_3d = true
		target.gui_disable_input = true
		target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if i>0:
			target.add_child(buffers[i-1])
			target.add_child(sheet(buffers[i-1],preload("res://game/camera/blur.gdshader")))
		buffers.append(target)
	add_child(buffers.back())
	world.custom_viewport = buffers.front()
	output = sheet(buffers.front(),preload("res://game/camera/bloom.gdshader"))
	output.material.set_shader_parameter("filtered",buffers.back().get_texture())
	add_child(output)
	move_child(world,-1)

func configure(quality:int):
	if quality!=1:
		if output:
			world.custom_viewport = get_viewport()
			output.free()
			buffers.back().free()
			buffers.clear()
			extent = Vector2i.ZERO
		return
	var port := get_viewport()
	var pixels:Vector2i = port.size
	var view := port.get_visible_rect().size
	if pixels.x<1 or pixels.y<1 or (pixels==extent and view==logical):
		return
	if not output:
		build()
	extent = pixels
	logical = view
	var dimensions := sizes(pixels)
	for i in buffers.size():
		buffers[i].size = dimensions[i]
		if i>0:
			buffers[i].get_child(1).size = dimensions[i]
	buffers[0].size_2d_override = Vector2i(view)
	buffers[0].size_2d_override_stretch = true
	output.size = view
