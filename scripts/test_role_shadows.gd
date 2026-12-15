extends SceneTree

class Probe extends "res://game/actors/sprites.gd":
	var calls := {}

	func role_shadow(point:Vector2,mounted:bool,tint:Color):
		calls[point] = mounted
		super.role_shadow(point,mounted,tint)

func _initialize():
	verify.call_deferred()

func verify():
	var args := OS.get_cmdline_user_args()
	var source := ZIPReader.new()
	var loader = preload("res://infra/content/asset_loader.gd").new()
	if args:
		assert(source.open(args[0])==OK)
	var sprites := Probe.new()
	root.add_child(sprites)
	var sizes := {"role_foot_shadow":Vector2i(210,96),"role_ride_shadow":Vector2i(280,108)}
	for key in sizes:
		var size:Vector2i = sizes[key]
		var texture:Texture2D = loader.texture(source,key) if args else ImageTexture.create_from_image(
			Image.create(size.x,size.y,false,Image.FORMAT_RGBA8))
		assert(texture and texture.get_size()==Vector2(size))
		sprites.textures[key] = texture
	if args:
		source.close()
	var foot := Vector2(200,300)
	var horse := Vector2(470,210)
	var parts := [[0,sprites.textures.role_foot_shadow,[0,0,15,15,-7,-7],5]]
	var peer := {"pos":horse,"id":1,"mounted":true,"parts":parts,"lift":42,"tint":Color.RED}
	var state := {"trial":{"actors":0},"origin":Vector2.ZERO,"area":Rect2(0,0,800,400),
		"focus":foot,"lift":80,"title":"","role_headers":true,"elapsed":0.0,"action":"NormalStand",
		"outfit":parts,"mounted":false,"players":[peer],"display":[0,0,0,0,0,0,0,0]}
	sprites.town = {"folks":[]}
	sprites.render(state)
	await process_frame
	await process_frame
	assert(sprites.calls.size()==2 and not sprites.calls[foot] and sprites.calls[horse])
	sprites.calls.clear()
	peer.mounted = false
	state.mounted = true
	state.display[5] = 1
	state.display[6] = 1
	sprites.render(state)
	await process_frame
	await process_frame
	assert(sprites.calls.size()==2 and sprites.calls[foot] and not sprites.calls[horse])
	sprites.free()
	if DisplayServer.get_name()!="headless":
		await verify_world_alignment()
	print("PASS shadow sprites, ground anchors, mount switch and hidden body layers")
	quit()

# Run with a display (including Xvfb) to exercise the real draw paths.
func verify_world_alignment():
	var viewport := SubViewport.new()
	viewport.size = Vector2i(160,100)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var sprites := Probe.new()
	sprites.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport.add_child(sprites)
	var dot := Image.create(4,4,false,Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	var image := ImageTexture.create_from_image(dot)
	# Shared atlas coordinates contain the legacy +140 Y basis. For this
	# 4x4 sample the upper edge is 130 pixels above the sprite pivot.
	var rect := [0,0,4,4,-2,140-130]
	var parts := [[0,image,rect,5]]
	var trail = preload("res://game/actors/sprite_trail.gd").new()
	trail.capture(Vector2(140,60),Color.WHITE,parts)
	sprites.textures = {"role_foot_shadow":image,"selection":image,"idle":image}
	sprites.clips = {"idle":{"count":1,"poses":[[rect]]}}
	sprites.town = {"folks":[]}
	sprites.state = {"trial":{"actors":0},"origin":Vector2.ZERO,"area":Rect2(0,0,160,100),
		"focus":Vector2(20,60),"title":"","role_headers":true,"elapsed":0.0,"action":"idle",
		"facing":0,"fraction":0.0,"selection":Vector2(60,60),"trail":trail,
		"players":[{"id":1,"pos":Vector2(60,60),"parts":parts,"lift":8.0}]}
	sprites.onscreen = [{"pos":Vector2(100,60),"slot":-1,"held":{"image":image,"rect":rect}}]
	await RenderingServer.frame_post_draw
	var shot := viewport.get_texture().get_image()
	# Same model offset for the baked leader, lifted peer, field unit and trail.
	for point in [Vector2i(20,50),Vector2i(60,42),Vector2i(100,50),Vector2i(140,50)]:
		assert(shot.get_pixelv(point).a>0.9)
		assert(shot.get_pixelv(point+Vector2i.UP).a==0)
	assert(shot.get_pixel(60,60).a>0.9 and shot.get_pixel(60,70).a>0.9)
	assert(sprites.state.players[0].pos==Vector2(60,60) and rect[5]==10)
	viewport.free()
	print("PASS world model origins, lifted layers, trail, unchanged selection, shadow and atlas")
