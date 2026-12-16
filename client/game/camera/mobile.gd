extends Node

# Place the world under this layer. Switching quality redirects the canvas,
# preserving nodes, input coordinates and the independent HUD layer.
class SceneLayer extends CanvasLayer:
	func _exit_tree():
		if custom_viewport and custom_viewport!=get_viewport():
			custom_viewport = get_viewport()

const Volume = preload("res://game/camera/volume.gd")
const VOLUME_FILTER = preload("res://game/camera/volume.gdshader")
var preset := 0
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

func build(dimensions:Array,plan:Dictionary):
	var mobile := OS.has_feature("mobile")
	# Nested viewports render deepest first, so the composite sees this frame.
	for i in dimensions.size():
		var target := SubViewport.new()
		target.disable_3d = true
		target.gui_disable_input = true
		target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if i>0:
			target.add_child(buffers[i-1])
			var filter := sheet(buffers[i-1],VOLUME_FILTER if plan else preload("res://game/camera/blur.gdshader"))
			if plan:
				Volume.setup(filter.material,plan,i,buffers,mobile)
			target.add_child(filter)
		buffers.append(target)
	add_child(buffers.back())
	world.custom_viewport = buffers.front()
	if plan:
		output = sheet(buffers.back(),VOLUME_FILTER)
		Volume.setup(output.material,plan,buffers.size(),buffers,mobile)
	else:
		output = sheet(buffers.front(),preload("res://game/camera/bloom.gdshader"))
		output.material.set_shader_parameter("filtered",buffers.back().get_texture())
	add_child(output)
	move_child(world,-1)

func configure(quality:int):
	if quality==0 and not output:
		return
	var port := get_viewport()
	var pixels:Vector2i = port.size
	var view := port.get_visible_rect().size
	if quality and (pixels.x<1 or pixels.y<1 or (preset==quality and pixels==extent and view==logical)):
		return
	if output and (quality!=preset or quality!=1):
		world.custom_viewport = port
		output.free()
		buffers.back().free()
		buffers.clear()
		extent = Vector2i.ZERO
	preset = quality
	if not preset:
		return
	var plan := Volume.layout(pixels,quality) if quality!=1 else {}
	var dimensions:Array = plan.sizes if plan else sizes(pixels)
	if not output:
		build(dimensions,plan)
	extent = pixels
	logical = view
	for i in buffers.size():
		buffers[i].size = dimensions[i]
		if i>0:
			buffers[i].get_child(1).size = dimensions[i]
	buffers[0].size_2d_override = Vector2i(view)
	buffers[0].size_2d_override_stretch = true
	output.size = view
