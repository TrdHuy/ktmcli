extends RefCounted

# Bản giả: nội dung sẵn sàng, mở một map, đọc hết ô nền; loa đổi nhạc; micro ghi một đoạn.
const Content = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

class FakeLibrary extends Content.Library:
	var state := {"phase":"idle","version":""}
	var assets := {}
	var pending := []
	var bad := 0
	func start(_settings: Dictionary, _measure: Variant) -> void:
		state = {"phase":"ready","version":"9"}
		assets = {"textures":{}}
	func answer(_accepted: bool) -> bool: return state.phase=="confirm"
	func status() -> Dictionary: return state
	func version() -> String: return state.version
	func app_version() -> int: return 1
	func take() -> Dictionary:
		var result := assets
		assets = {}
		return result
	func peek() -> Dictionary: return assets
	func first_screen(_app_version: int) -> Dictionary: return {}
	func login_art() -> Dictionary: return {}
	func welcome_art() -> Dictionary: return {}
	func roster_art(_animated: bool) -> Dictionary: return {}
	func release_roster() -> void: pass
	func load_region(id: int, definition: Dictionary, progress: Dictionary) -> Dictionary:
		if definition.is_empty():
			progress.map_error = "Không có map"
			return {}
		return {"id":id}
	func prepare_region(_id: int, _progress: Dictionary) -> void: pass
	func busy() -> bool: return false
	func retire_scene() -> void: pass
	func reading_scene() -> bool: return false
	func preview(_id: int, _measure: Variant) -> Texture2D: return null
	func focus(slots: Array) -> void: pending = slots.filter(func(id): return id>0)
	func prefetch() -> void: pending.pop_front()
	func next_tile() -> int: return pending.pop_front() if pending else 0
	func left_tiles() -> int: return pending.size()
	func prepare_tile(id: int, _onscreen: bool) -> bool:
		bad = id if id==9 else bad
		return id!=9
	func tiles(_ids: Array, _margin: Array) -> Dictionary: return {}
	func failed_tile() -> int: return bad
	func clear_tiles() -> void: bad = 0
	func unit_clip(_resource: String, _direction: int, _motion: String) -> Dictionary: return {}
	func layers(_request: Dictionary) -> Dictionary: return {}
	func spell_clip(_id: int, _phase: String, _direction: int) -> Dictionary: return {}
	func cast_sound(_name: String) -> Dictionary: return {}
	func music(_key: String) -> AudioStreamWAV: return null
	func outfit() -> Dictionary: return {}
	func world_pack() -> Dictionary: return {}
	func world_art(_pack: Dictionary) -> Dictionary: return {}
	func release_world() -> void: pass
	func failed_pack() -> int: return 0
	func retry_pack(_serial: int) -> void: pass
	func bonus_listing(_maps: Dictionary) -> Dictionary: return {}
	func bonus_download(_id: int, _progress: Dictionary) -> String: return ""
	func cancel_bonus() -> void: pass
	func buffer_report() -> Dictionary: return {}

class FakeSpeakers extends Content.Speakers:
	var sounds := {}
	var login := false
	var request := 0
	var track:AudioStreamWAV
	var rules := {}
	func bind(table: Dictionary, rules_ := {}) -> void:
		sounds = table
		rules = rules_
	func has(sound: String) -> bool: return sounds.has(sound)
	func clip(sound: String) -> AudioStreamWAV: return sounds.get(sound)
	var played := []
	func play(sound: String, _level: int) -> void:
		if rules.has(sound) or has(sound):
			played.append(sound)
	func set_owner_role(_id: int) -> void: pass
	func speak(_pose: String, _cycle: int, _cue: String) -> void: pass
	func set_voice_level(_level: int) -> void: pass
	func sync_units(_cues: Dictionary, _level: int) -> void: pass
	func play_spells(_cues: Dictionary, _level: int, _rate: float) -> void: pass
	func stop_spells() -> void: pass
	func begin_login() -> int:
		if login:
			return 0
		login = true
		request += 1
		return request
	func login_ready(answer: int, clip_: AudioStreamWAV) -> void:
		if login and answer==request:
			track = clip_
	func login_playing() -> bool: return login and track!=null
	func in_login() -> bool: return login
	func change(clip_: AudioStreamWAV, keep_login := false) -> void:
		if not (login and keep_login):
			attach(clip_)
	func attach(clip_: AudioStreamWAV) -> void:
		login = false
		request += 1
		track = clip_
	func playing_map() -> bool: return not login and track!=null
	func advance(_delta: float, _level: int) -> void: pass

class FakeRecorder extends Content.Recorder:
	var live := false
	var bytes := PackedByteArray()
	func record() -> bool:
		live = true
		return true
	func recording() -> bool: return live
	func interrupted() -> bool: return false
	func stop() -> bool:
		live = false
		bytes = PackedByteArray([1])
		return true
	func result() -> PackedByteArray: return bytes
	func preview() -> void: pass
	func play(_audio: PackedByteArray) -> void: pass
	func release() -> void:
		live = false
		bytes = PackedByteArray()

class FakeLayers extends Content.MapLayers:
	var opened := 0
	var ready := false
	func open(id: int) -> Dictionary:
		opened = id
		ready = false
		return {"map":id,"props":[{"kind":"cay","image":null,"box":Rect2(10,20,30,40),"foot":Vector2(25,22),"hinge":-1.0}],
			"water":{},"smoke":PackedVector2Array(),"lamps":PackedVector2Array(),"petals":PackedVector3Array()} if id==5 else {}
	func tile_ids() -> Array: return [1,2] if opened==5 else []
	func tiles(ids: Array, _margin: Array) -> Dictionary:
		var out := {}
		if ready:
			for id in ids:
				out[id] = null
		ready = opened==5
		return out
	func close() -> void:
		opened = 0
		ready = false

func run():
	var library := FakeLibrary.new()
	library.start({"origin":"http://127.0.0.1/","app_version":1},null)
	check(library.peek().has("textures") and library.take().has("textures") and library.take().is_empty(),"bảng dùng chung lấy đúng một lần")
	var progress := {}
	check(library.load_region(1,{},progress).is_empty() and progress.has("map_error"),"map hỏng thì có câu báo")
	library.focus([0,4,9])
	check(library.left_tiles()==2,"chỗ nằm ngoài map không tính là ô")
	var broken := 0
	while library.left_tiles():
		var id := library.next_tile()
		if not library.prepare_tile(id,true):
			broken = id
	check(broken==9 and library.failed_tile()==9 and library.next_tile()==0,"biết ô nào hỏng")
	library.free()

	var speakers := FakeSpeakers.new()
	var clip := AudioStreamWAV.new()
	var request := speakers.begin_login()
	check(request>0 and speakers.begin_login()==0,"nhạc đăng nhập chỉ mở một lần")
	speakers.change(clip,true)
	check(speakers.in_login(),"nhạc map chờ màn đăng nhập xong")
	speakers.attach(clip)
	speakers.login_ready(request,null)
	check(speakers.playing_map() and speakers.track==clip,"nhạc đăng nhập tới muộn thì bỏ")
	speakers.bind({"click":clip})
	speakers.play("click",60)
	speakers.play("jade_click",60)
	check(speakers.played==["click"],"chưa có gói âm thì chỉ có tiếng bấm cũ, tên khác im")
	speakers.bind({"click":clip,"jade_click_1.wav":clip},{"jade_click":{"tep":["jade_click_1.wav"],"toi_da":2,"cach_ms":50}})
	speakers.play("jade_click",60)
	check(speakers.played==["click","jade_click"],"có gói âm thì tìm theo tên gốc")
	speakers.free()

	var recorder := FakeRecorder.new()
	check(recorder.record() and recorder.stop() and recorder.result().size()==1,"ghi xong thì có bản ghi")
	recorder.release()
	check(recorder.result().is_empty(),"thả ra thì xóa bản ghi")
	recorder.free()

	var layers := FakeLayers.new()
	check(layers.open(1).is_empty() and layers.tile_ids().is_empty() and layers.tiles([1],[]).is_empty(),"map không có gói lớp thì mọi thứ rỗng")
	var scenery := layers.open(5)
	check(scenery.keys()==Content.MapLayers.KEYS.keys() and scenery.props[0].keys()==Content.MapLayers.KEYS.props,"bảng lớp có đủ khóa")
	check(layers.tiles([1,2],[]).is_empty() and layers.tiles([1,2],[]).size()==2,"ô bỏ cây chưa đủ thì rỗng, đủ thì trả hết")
	layers.close()
	check(layers.tiles([1],[]).is_empty(),"đóng rồi thì không còn ô")
	return problems
