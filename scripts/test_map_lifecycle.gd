extends SceneTree

const Layers = preload("res://src/game/world/map_layers.gd")
const Cover = preload("res://src/ui/loading.gd")
const VIEW := Vector2(1280,720)
const SPAWN := Vector2(1024,1024)

class LocalDriver extends "res://src/infra/network/driver/session.gd":
	var started := []
	var waiting := false
	func begin_play() -> bool:
		started.append(map_id)
		waiting = true
		await get_tree().process_frame
		waiting = false
		return true

class LocalContent extends "res://src/infra/content/updater.gd":
	var reads := []
	var missing_music := false
	var image := ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	func load_region(id:int,_definition:Dictionary,progress:Dictionary) -> Dictionary:
		await prepare_region(id,progress)
		return {"id":id}
	func preview(id:int,measure=null) -> Texture2D:
		assert(measure!=null and measure.get("music_read",false))
		reads.append(id)
		await get_tree().process_frame
		return image
	func soundtrack(_id:int,measure=null) -> AudioStreamWAV:
		assert(measure!=null)
		measure.music_read = true
		if missing_music:
			return null
		var clip := AudioStreamWAV.new()
		clip.data = PackedByteArray([0,0,0,0])
		return clip

class Services extends "res://src/infra/services.gd":
	var decoded := []
	var broken := 0
	func prepare_tile(id:int,onscreen:bool) -> bool:
		decoded.append([id,onscreen])
		return id!=broken
	func _ready():
		connection.driver.free()
		connection.driver = LocalDriver.new()
		perf = connection.driver.perf
		content.free()
		content = LocalContent.new()
		super()
	func tiles(ids:Array,_margin:Array=[]) -> Dictionary:
		decoded.append(ids.duplicate())
		return {}

func _initialize():
	verify.call_deferred()

func transition(service,id:int,cancel:=false):
	var driver = service.connection.driver
	driver.map_id = id
	driver.spawn = SPAWN
	service.connection.phase = "loading_region"
	service.content.loader.visible[901] = service.content.image
	service.decoded.clear()
	var prior:Dictionary = service.content.actors
	service.load_pending()
	assert(prior.gate.retired and not is_same(prior,service.content.actors))
	assert(not service.content.loader.visible.has(901))
	var history := []
	var percents := []
	var cancelled := false
	var login:bool = service.music.login
	var counted := false
	var cover := Cover.new()
	root.add_child(cover)
	while service.loading:
		var status:Dictionary = service.loading_status()
		cover.report(status)
		# The world still ticks underneath the loading panel, initially with
		# the old map's tile keys. Never decode them from the new archive.
		assert(not service.world_tiles(6,[901],"loading_region"))
		assert(not service.world_tiles(id,[902],"loading_region"))
		if status.has("region"):
			var ids := Layers.entrance(status.region,status.spawn,VIEW,300.0)
			assert(ids.visible==[1,2,4,5] and ids.slots.size()==60 and ids.slots.count(-1)==51)
			service.queue_tiles(ids)
		if status.has("stage") and status.stage not in history:
			history.append(status.stage)
		if status.has("percent"):
			percents.append(cover.value)
		if service.loading.get("stage")=="complete" and not counted:
			assert(service.music.login==login and service.music.silent==1)
			service.background(0.09,0,"loading_region")
			counted = true
		if driver.waiting:
			assert(counted and not service.music.login and service.music.stream)
			service.background(0.92,0,"loading_region")
			assert(service.music.silent==2 and service.music.last_level==0)
			assert(not service.music.playing and is_zero_approx(service.music.volume_linear))
		if status.get("stage")=="minimap":
			assert(cover.value==95 and not service.music.stream)
			if cancel and service.content.reads.back()==id:
				service.connection.phase = "guest"
				cancelled = true
		await process_frame
	cover.free()
	# The music read returns synchronously, so the panel never sees that
	# stage. The diagnostic timings must still include it exactly once.
	var expected := ["scene_objects","map_music","map_tiles"]
	if not service.broken:
		expected.append("minimap")
	if not cancel and not service.broken:
		expected.append_array(["map_2d_ready","wait_server"])
	var stages:String = service.perf.stages+" "+service.perf.previous+"Ms="
	var cursor := -1
	for stage in expected:
		var key:String = " "+stage+"Ms="
		assert(stages.count(key)==1 and stages.find(key)>cursor,stages)
		cursor = stages.find(key)
	assert((" map_2d_readyMs=" in stages)==(not cancel and not service.broken))
	if service.broken:
		assert(service.connection.phase=="resource_error" and service.decoded.back()==[service.broken,false])
		assert("minimap" not in history and not service.music.stream and not service.local_preview)
		assert(service.content.loader.map_tiles.slots.is_empty())
		return
	assert(service.decoded==[[1,true],[4,true],[7,false],[2,true],[5,true],[8,false],[3,false],[6,false],[9,false]])
	assert(percents.front()==83 and percents.back()==95)
	for i in range(1,percents.size()):
		assert(percents[i]>=percents[i-1] and percents[i] in [83,85,86,87,88,90,91,92,93,95])
	assert(history.slice(0,3)==["initialize","components","minimap"])
	if cancel:
		assert(cancelled and not service.local_preview and not service.music.stream)
		assert("complete" not in history)
	else:
		assert(service.music.stream and history.back()=="complete" and service.music.silent==2)
		assert(service.connection.phase=="playing")
		service.world_tiles(6,[901],"playing")
		assert(service.decoded.size()==9)
		service.world_tiles(id,[1,2],"playing")
		assert(service.decoded.size()==10 and service.decoded.back()==[1,2])

# Cached terrain is still playable when the optional preview and music
# both fail. The old scene must not supply either one on re-entry.
func reenter_without_media(service):
	service.content.missing_music = true
	service.content.image = null
	service.connection.phase = "loading_region"
	service.decoded.clear()
	service.load_pending()
	var complete := false
	while service.loading:
		var status:Dictionary = service.loading_status()
		if status.has("region"):
			service.queue_tiles(Layers.entrance(status.region,status.spawn,VIEW,300.0))
		if status.get("stage")=="complete":
			complete = true
		await process_frame
	assert(complete and service.connection.phase=="playing" and service.decoded.size()==9)
	assert(not service.local_preview and not service.music.stream and not service.music.silent)
	service.content.missing_music = false
	service.content.image = ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	print("PASS cached terrain re-entry without optional music or minimap")

func check_gate_render():
	const Radar = preload("res://src/game/radar.gd")
	var crowd := preload("res://src/game/actors/crowd.gd").new()
	preload("res://tests/portals.gd").run(crowd.portals)
	var points := {"portal":[[8,"City",39,40,10,7,1400,800,100],[9,"Missing",20,30,99]]}
	var maps := {"10":{"Name":"Town","MapType":"city","Level":10}}
	crowd.reset(true,points,maps)
	var area := Rect2(-100,-100,200,200)
	var rows := crowd.visible(area,Vector2.ZERO)
	assert(rows.size()==1 and rows[0].portal and rows[0].title=="City")
	var hidden := [0,0,0,1,0,0,0,1]
	var stale := crowd.next(rows,hidden)
	assert(stale.resource=="portal" and stale.direction==0 and stale.motion=="normalstand1")
	crowd.reset(false,{},maps)
	assert(not crowd.visible(area,Vector2.ZERO))
	crowd.reset(true,points,maps)
	rows = crowd.visible(area,Vector2.ZERO)
	var request := crowd.next(rows,hidden)
	var clip := {"image":ImageTexture.new(),"frames":[[0,0,1,1],[1,0,1,1]]}
	crowd.complete(stale,clip)
	assert(not crowd.clips and not crowd.pending.is_empty())
	crowd.complete(request,clip)
	crowd.animate(rows,0,hidden)
	assert(crowd.frame(rows[0],0).rect==clip.frames[0])
	crowd.animate(rows,0.5,hidden)
	assert(crowd.frame(rows[0],0.5).rect==clip.frames[1])
	crowd.animate(rows,1.0,hidden)
	crowd.animate(rows,1.01,hidden)
	assert(crowd.frame(rows[0],1.01).rect==clip.frames[0])
	var state := {"trial":{"actors":0},"focus":Vector2.ZERO,"hero":Vector2.ZERO,"players":[]}
	var data := {"phase":"playing","npc_states":[],"residents":{},"monsters":{},"gather_points":{},"nearby":{},"bot_headers":{}}
	var visible := Radar.project(state,data,crowd.portals.active,true,false)
	assert(visible.rows.size()==2 and visible.rows[0].sprite=="Teleport Icon")
	assert(visible.rows[0].width==250 and visible.rows[0].offset==rows[0].pos)
	assert(not Radar.project(state,data,crowd.portals.active,false,false).rows)
	crowd.reset(false,{},maps)
	assert(not crowd.players and not crowd.clips and not crowd.portals.active)

func verify():
	check_gate_render()
	var service := Services.new()
	root.add_child(service)
	service.perf.enabled = true
	for id in [7,8,9]:
		service.maps[str(id)] = {"Name":"map","PartWidth":1024,"PartHeight":1024,"HorizontalCount":3,"VerticalCount":3,"ShowMiniMap":id!=8}
	assert(service.music.begin_login()>0)
	await transition(service,7)
	assert(await service.preview(7)==service.content.image and service.content.reads==[7])
	var music = service.music
	service.background(0.19,45,"playing")
	assert(music.last_level==0)
	service.background(0.01,45,"playing")
	assert(is_equal_approx(music.volume_linear,0.45))
	service.background(0.1,80,"playing")
	assert(music.last_level==45)
	service.background(0.1,80,"playing")
	assert(is_equal_approx(music.volume_linear,0.8))
	# The region can remain cached for re-entry. Its presentation resources
	# must still become unreachable when the player leaves the scene.
	var loader = service.content.loader
	loader.visible[1] = ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	var layer:WeakRef = weakref(loader.visible[1])
	var preview:WeakRef = weakref(service.local_preview)
	var audio:WeakRef = weakref(music.stream)
	service.content.image = ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	service.background(0.1,80,"guest")
	assert(not service.local_preview and not music.stream)
	assert(not loader.visible and not loader.map_tiles.slots and not loader.map_tiles.packed)
	await process_frame
	assert(not layer.get_ref() and not preview.get_ref() and not audio.get_ref())
	print("PASS map unload releases tile, minimap and music before re-entry")
	await reenter_without_media(service)
	await transition(service,8)
	assert(not service.local_preview and service.content.reads==[7,7] and music.last_level==0)
	await transition(service,9,true)
	assert(service.content.reads==[7,7,9] and service.connection.driver.started==[7,7,8])
	service.broken = 7
	await transition(service,7)
	assert(service.connection.driver.started==[7,7,8])
	service.connection.driver.map_id = 999
	service.connection.phase = "loading_region"
	await service.load_pending()
	assert(service.connection.phase=="resource_error" and "999" in service.connection.driver.failure)
	assert(service.connection.driver.failure_title=="Lỗi nghiêm trọng")
	service.free()
	print("PASS map lifecycle")
	quit()
