# Lưới đi lại, vùng ảnh, khung gói tin thử và danh mục gói nội dung.
extends "parts/suite.gd"

const Channel = preload("parts/channel.gd")
const Catalog = preload("res://src/infra/content/catalog.gd")

func cases() -> Array[Callable]:
	return [check_grid,check_regions,check_frames,check_catalog,check_manual_scripts]

func check_grid():
	var map_probe = preload("res://src/game/world/terrain.gd").new()
	map_probe.mask.resize(1024*1024)
	map_probe.mask[1*1024+2] = 1
	assert(map_probe.walkable(Vector2(39.99,40)))
	assert(not map_probe.walkable(Vector2(40,40)))
	assert(not map_probe.walkable(Vector2(40,39.99)))
	assert(not map_probe.walkable(Vector2(-0.5,40)))
	map_probe.mask[2*1024+2] = 1
	assert(map_probe.route(Vector2(25,45),Vector2(50,59))==[Vector2(25,45),Vector2(50,59)])
	assert(map_probe.route(Vector2(25,45),Vector2(50,25)).is_empty())
	map_probe.free()
	print("PASS movement grid boundary and axis order")

func check_regions():
	const Sprites = preload("res://src/game/stage/sprites.gd")
	assert(Sprites.valid_region([0,0,8,8,-1,-1],Vector2(8,8)))
	assert(not Sprites.valid_region([1,0,8,8,0,0],Vector2(8,8)))
	assert(not Sprites.valid_region(null,Vector2(8,8)))
	print("PASS invalid sprite regions")

func check_frames():
	var inbox := Channel.new()
	var greeting := Channel.wrap({"op":"hello"})
	assert(inbox.consume(greeting.slice(0,3)).is_empty())
	var replies := inbox.consume(greeting.slice(3)+Channel.wrap({"op":"enter"}))
	assert(replies.size()==2 and replies[1].op=="enter")
	inbox.consume("ffffffff".hex_decode())
	assert(inbox.rejected)

func check_catalog():
	assert(not Catalog.valid({"schema":2},1))
	assert(Catalog.required({})==["world","actors"])
	assert(Catalog.required({"intro":{}})==["world","actors","intro"])
	var intro_clip := {"first":4,"repeat":2,"start":0,"stop":1,"scale":2,"frames":[[0,1,15,15,-42,7]]}
	const IntroLoader = preload("res://src/infra/content/asset_loader.gd")
	assert(IntroLoader.valid_intro(intro_clip,Vector2(16,16)))
	intro_clip.frames[0][2] = 17
	assert(not IntroLoader.valid_intro(intro_clip,Vector2(16,16)))

# CI không chạy được các script này (cần C#, màn hình hoặc máy chủ thử), nhưng chúng vẫn phải biên dịch được.
func check_manual_scripts():
	var folder:String = get_script().resource_path.get_base_dir()
	for name in ["reference/content","reference/game","reference/network","gpu_checks","loopback_check","client_field"]:
		var script:GDScript = load("%s/%s.gd"%[folder,name])
		assert(script and script.can_instantiate(),"không biên dịch được "+name)
	print("PASS manual scripts compile")
