# Cửa của cảnh: sprites.gd xếp lớp và vẽ, crowd.gd chạy hoạt cảnh của đám đông, equipment_glow.gd làm vũ khí phát sáng.
extends "contract/stage.gd"

const Glow = preload("equipment_glow.gd")
var sprites := preload("sprites.gd").new()
var crowd = sprites.crowd

func _init():
	add_child(sprites)

# leader giữ nguyên bảng game đưa vào: trang phục tải thêm được gộp vào chính bảng đó.
func load_art(textures:Dictionary,leader:Dictionary,bodies:Dictionary) -> void:
	sprites.textures = textures.duplicate()
	sprites.clips = leader
	sprites.player_clips = bodies
	sprites.player_sheets = textures.duplicate()

func add_textures(textures:Dictionary) -> void:
	sprites.textures.merge(textures,true)

func enter(playing:bool,points:Array,maps:Variant) -> void:
	crowd.reset(playing,{"portal":points},maps)
	sprites.props.clear()

func release() -> void:
	sprites.release_frame()

func live() -> bool:
	return crowd.live

func generation() -> int:
	return crowd.generation

func set_rows(units:Array) -> void:
	crowd.replace({"units":units})

func rows() -> Array:
	return crowd.units

func set_monsters(alive:Dictionary,fallen:Dictionary) -> void:
	crowd.moving = alive
	crowd.fallen = fallen

func set_looks(looks:Dictionary) -> void:
	crowd.looks = looks

func respawn(id:int,template:int) -> void:
	crowd.respawn(id,template)

func retire_npc(id:int,template:int) -> void:
	crowd.retire_npc(id,template)

func watch(id:int,hero:Vector2,now:int) -> void:
	crowd.watch(id,hero,now)

func follow_hero(hero:Vector2,now:int) -> void:
	crowd.orient(hero,now)

func gates() -> Array:
	return crowd.portals.active

func tick_gates(now:int,zones:PackedByteArray,side:int) -> void:
	crowd.portals.tick(now,zones,side)

func collect(area:Rect2,origin:Vector2) -> void:
	sprites.collect_units(area,origin)

func onscreen() -> Array:
	return sprites.onscreen

func next_clip(display:Array) -> Dictionary:
	return crowd.next(sprites.onscreen,display)

func complete(request:Dictionary,clip:Dictionary) -> void:
	crowd.complete(request,clip)

func animate(elapsed:float,display:Array) -> void:
	crowd.animate(sprites.onscreen,elapsed,display)

func render(scene:Dictionary) -> void:
	sprites.render(scene)

func frame() -> Dictionary:
	return sprites.state

func sounds(elapsed:float) -> Dictionary:
	return crowd.sounds(sprites.onscreen,elapsed)

func clips() -> Dictionary:
	return crowd.clips

func leader_drawn() -> bool:
	return sprites.leader_visible(sprites.state)

func entry_drawn(entry:Dictionary) -> bool:
	return crowd.frame(entry,sprites.state.get("elapsed",0.0)).get("image")!=null

func retry(entry:Dictionary) -> bool:
	return crowd.unavailable.erase(entry.key)

func reload_glow(id:int,at:int) -> void:
	sprites.shine.reload_at(id,at)

func keep_glow(id:int,style:Dictionary,prefs:Array) -> void:
	if sprites.shine.active.has(id):
		sprites.shine.outside(id,style,prefs)

func forget_glow(id:int) -> void:
	sprites.shine.forget(id)

func glow_preview(poses:Array,style:Dictionary) -> Dictionary:
	return Glow.preview(poses,style)
