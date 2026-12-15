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
	print("PASS shadow sprites, ground anchors, mount switch and hidden body layers")
	quit()
