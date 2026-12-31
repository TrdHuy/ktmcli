# Cửa của gói nội dung: updater.gd kiểm, tải và đọc gói; phần này giữ ảnh dùng chung giữa các lần mở bảng.
extends "contract/library.gd"

const Buffers = preload("browser_buffers.gd")
var packs := preload("updater.gd").new()
var intro := preload("first_screen.gd").new()
var bundles := preload("sprite_bundles.gd").new()
var offline := preload("offline_maps.gd").new()
var roster_key := ""
var world_key := ""

func _init():
	add_child(packs)

# Ảnh đã trả vẫn nằm lại một lúc cho lần mở sau; hết thì thôi quét.
func _process(_delta:float):
	bundles.collect()
	if bundles.bundles.size()<=int(not roster_key.is_empty())+int(not world_key.is_empty()):
		set_process(false)

func start(settings:Dictionary,measure:Variant) -> void:
	await packs.start(settings,measure,true)

func answer(accepted:bool) -> bool:
	return packs.answer_update(accepted)

func status() -> Dictionary:
	return packs.download_status()

func version() -> String:
	return packs.active.get("version","")

func app_version() -> int:
	return packs.settings.get("app_version",0)

func take() -> Dictionary:
	var result:Dictionary = packs.assets
	packs.assets = {}
	# Âm giao diện đi cùng bộ hình. ui chỉ cần biết gói có những âm nào, nên không giữ byte WAV thêm một bản.
	var kit:Dictionary = result.get("visuals",{}).get("kit",{})
	if kit.has("am"):
		var voices := preload("interface_sounds.gd").read(kit.am)
		kit.am = voices.rules
		result.sounds = result.get("sounds",{}).merged(voices.clips)
		result.cues = voices.rules
	return result

func peek() -> Dictionary:
	return packs.assets

func intro_pack() -> Dictionary:
	return packs.active.get("packs",{}).get("intro",{})

func first_screen(version_code:int) -> Dictionary:
	var fresh := preload("interface_kit.gd").new().opening()
	return fresh.merged(intro.cached(packs.store,version_code,fresh.get("nen_tai")))

func login_art() -> Dictionary:
	return intro.controls(packs.store,intro_pack())

func welcome_art() -> Dictionary:
	var pack := intro_pack()
	return packs.loader.welcome_art(packs.store.path(pack)) if pack else {}

func roster_art(animated:bool) -> Dictionary:
	var pack := intro_pack()
	if not pack:
		release_roster()
		return {}
	var path:String = packs.store.path(pack)
	if roster_key!=path:
		release_roster()
	# Chỉ giữ ảnh giao diện. Hoạt cảnh lớn thuộc về màn chọn nhân vật.
	var art:Dictionary = packs.loader.roster_art(path,animated,bundles.atlas(path,"role_intro"))
	if not roster_key and art.get("skins"):
		bundles.acquire(path,{"role_intro":art.skins})
		roster_key = path
	return art

func release_roster() -> void:
	if roster_key:
		bundles.release(roster_key)
		roster_key = ""
		set_process(true)

func load_region(id:int,definition:Dictionary,progress:Dictionary) -> Dictionary:
	return await packs.load_region(id,definition,progress)

func prepare_region(id:int,progress:Dictionary) -> void:
	await packs.prepare_region(id,progress)

func busy() -> bool:
	return packs.busy

func retire_scene() -> void:
	packs.retire_index()

func reading_scene() -> bool:
	return not packs.packages.active.is_empty()

func preview(id:int,measure:Variant) -> Texture2D:
	return await packs.preview(id,measure)

func focus(slots:Array) -> void:
	packs.loader.map_tiles.focus(slots)

func prefetch() -> void:
	packs.loader.map_tiles.prefetch(packs.loader.terrain)

func next_tile() -> int:
	var pending:Array = packs.loader.map_tiles.pending
	return pending.pop_front() if pending else 0

func left_tiles() -> int:
	return packs.loader.map_tiles.pending.size()

func prepare_tile(id:int,onscreen:bool) -> bool:
	return await packs.loader.prepare_tile(id,onscreen)

func tiles(ids:Array,margin:Array) -> Dictionary:
	return packs.loader.tiles(ids,margin)

func failed_tile() -> int:
	return packs.loader.map_tiles.failed

func clear_tiles() -> void:
	packs.loader.clear_tiles()

func unit_clip(resource:String,direction:int,motion:String) -> Dictionary:
	return await packs.unit_clip(resource,direction,motion)

func layers(request:Dictionary) -> Dictionary:
	return await packs.layers(request)

func spell_clip(id:int,phase:String,direction:int) -> Dictionary:
	return await packs.spell_clip(id,phase,direction)

func cast_sound(sound:String) -> Dictionary:
	return await packs.cast_sound(sound)

func music(key:String) -> AudioStreamWAV:
	return await packs.music_track(key)

func outfit() -> Dictionary:
	return await packs.outfit()

func world_pack() -> Dictionary:
	return await packs.world_pack()

# Bản đồ và các trang con dùng chung một bộ ảnh đã kiểm. Không giữ bộ đọc dở, kể cả khi bộ cũ còn trong bộ nhớ.
func world_art(pack:Dictionary) -> Dictionary:
	var key:String = "world/"+pack.sha256.to_lower() if pack else ""
	if key!=world_key:
		release_world()
	if not key:
		return {}
	var images := bundles.atlas(key,"world")
	if not images:
		images = packs.world_art(pack)
		if not images or images.values().has(null):
			return images
	if not world_key and bundles.acquire(key,{"world":images}):
		world_key = key
	return images

func release_world() -> void:
	if world_key:
		bundles.release(world_key)
		world_key = ""
		set_process(true)

func failed_pack() -> int:
	return packs.packages.prompt()

func retry_pack(serial:int) -> void:
	packs.packages.answer(serial)

func bonus_listing(maps:Dictionary) -> Dictionary:
	return await offline.listing(packs,maps)

func bonus_download(id:int,progress:Dictionary) -> String:
	return await offline.download(packs,id,progress)

func cancel_bonus() -> void:
	offline.clear()

func buffer_report() -> Dictionary:
	return Buffers.snapshot()
