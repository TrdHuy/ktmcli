extends RefCounted

# Bản giả: một con quái trên màn, hình tới sau.
const Stage = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

class FakeTrail extends Stage.Trail:
	var points := 3
	func advance(_dt: float) -> void: points -= 1
	func clear() -> void: points = 0

class FakeStage extends Stage.Stage:
	var turn := 0
	var active := false
	var list := []
	var seen := []
	var ready_clips := {}
	var pending := ""
	var last := {}
	func load_art(_textures: Dictionary, _leader: Dictionary, _bodies: Dictionary) -> void: pass
	func add_textures(_textures: Dictionary) -> void: pass
	func enter(playing: bool, _gates: Array, _maps: Variant) -> void:
		turn += 1
		active = playing
		list = []
		ready_clips = {}
		pending = ""
	func release() -> void: last = {}
	func live() -> bool: return active
	func generation() -> int: return turn
	func set_rows(value: Array) -> void: list = value if active else []
	func rows() -> Array: return list
	func set_monsters(_alive: Dictionary, _fallen: Dictionary) -> void: pass
	func set_looks(_looks: Dictionary) -> void: pass
	func respawn(_id: int, _template: int) -> void: pass
	func retire_npc(_id: int, _template: int) -> void: pass
	func watch(_id: int, _hero: Vector2, _now: int) -> void: pass
	func follow_hero(_hero: Vector2, _now: int) -> void: pass
	func gates() -> Array: return []
	func tick_gates(_now: int, _zones: PackedByteArray, _side: int) -> void: pass
	func collect(area: Rect2, origin: Vector2) -> void:
		seen = []
		for row in list:
			var at := origin+Vector2(row[3],-row[4])
			if area.has_point(at):
				seen.append({"actor":[row[0],row[1],true],"key":"%d/0/normalstand1"%row[1],"pos":at,"hostile":true,"portal":false})
	func onscreen() -> Array: return seen
	func next_clip(_display: Array) -> Dictionary:
		if pending or seen.is_empty() or ready_clips.has(seen[0].key):
			return {}
		pending = seen[0].key
		return {"key":pending,"generation":turn}
	func complete(request: Dictionary, clip: Dictionary) -> void:
		if request.generation==turn and request.key==pending:
			ready_clips[pending] = clip
			pending = ""
	func animate(_elapsed: float, _display: Array) -> void: pass
	func render(state: Dictionary) -> void: last = state
	func frame() -> Dictionary: return last
	func sounds(_elapsed: float) -> Dictionary: return {}
	func clips() -> Dictionary: return ready_clips
	func leader_drawn() -> bool: return not last.is_empty()
	func entry_drawn(entry: Dictionary) -> bool: return ready_clips.has(entry.key)
	func retry(_entry: Dictionary) -> bool: return false
	func reload_glow(_id: int, _frame: int) -> void: pass
	func keep_glow(_id: int, _style: Dictionary, _prefs: Array) -> void: pass
	func forget_glow(_id: int) -> void: pass
	func glow_preview(_poses: Array, _style: Dictionary) -> Dictionary: return {}

func run():
	var stage := FakeStage.new()
	var rows := [[7,100,"Sói",10,10,0,true]]
	stage.set_rows(rows)
	check(stage.rows().is_empty(),"chưa vào cảnh thì không nhận đám đông")
	stage.enter(true,[],null)
	stage.set_rows(rows)
	stage.collect(Rect2(0,-20,40,40),Vector2.ZERO)
	check(stage.onscreen().size()==1 and not stage.entry_drawn(stage.onscreen()[0]),"thấy quái nhưng chưa có hình")
	var request := stage.next_clip([])
	check(request.has("key") and stage.next_clip([]).is_empty(),"mỗi lúc chỉ hỏi một hình")
	stage.enter(true,[],null)
	stage.complete(request,{"image":1})
	check(stage.clips().is_empty(),"hình của cảnh cũ tới muộn thì bỏ")
	stage.render({"focus":Vector2.ZERO})
	check(stage.leader_drawn(),"vẽ rồi thì kiểm được nhân vật chính")
	stage.release()
	check(stage.frame().is_empty(),"rời cảnh thì thôi giữ khung vừa vẽ")
	stage.free()
	var trail := FakeTrail.new()
	trail.advance(0.1)
	trail.clear()
	check(trail.points==0,"xóa bóng ngay")
	return problems
