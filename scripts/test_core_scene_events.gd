extends SceneTree

# Sit and flight postures, debug marks, people lookups and hotkey uploads
# from ktmcore state/scene against the GDScript originals on seeded packets.
const Proto = preload("res://src/infra/network/driver/proto.gd")
const Posture = preload("res://src/infra/network/driver/posture.gd")
const PostureOld = preload("../out/baseline/infra/network/driver/posture.gd")
const Marks = preload("res://src/infra/network/driver/scene_marks.gd")
const MarksOld = preload("../out/baseline/infra/network/driver/scene_marks.gd")
const OtherRoles = preload("res://src/infra/network/driver/other_roles.gd")
const OtherRolesOld = preload("../out/baseline/infra/network/driver/other_roles.gd")
const Hotkeys = preload("res://src/infra/network/driver/hotkeys.gd")
const HotkeysOld = preload("../out/baseline/infra/network/driver/hotkeys.gd")
const Entity = preload("res://src/infra/network/driver/entity.gd")
const EntityOld = preload("../out/baseline/infra/network/driver/entity.gd")
const RUNS := 3000

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("scene events %s: %s != %s"%[label,actual,expected])

func varint(value:int) -> PackedByteArray:
	var out := PackedByteArray()
	while value>=0x80:
		out.append((value&0x7F)|0x80)
		value >>= 7
	out.append(value)
	return out

func marks_body(rng:RandomNumberGenerator) -> PackedByteArray:
	var body := PackedByteArray()
	for i in rng.randi_range(0,4):
		var seconds:float = [1.5,0.0,-2.0,INF,30.25][rng.randi_range(0,4)]
		var item := Proto.encode("g2_c_show_debug_object",{1:rng.randi_range(0,5000),2:rng.randi_range(0,5000),
			3:rng.randi_range(-2,90),4:seconds})
		body.append(0x0A)
		body.append_array(varint(item.size()))
		body.append_array(item)
	return body

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 45016
	var tested := Hotkeys.new()
	var plain := HotkeysOld.new()
	plain.mirror = null
	expect(tested.mirror!=null,mode!="script","mirror")
	var roles := [{30:"1|2",31:"7_0"},{30:"1|2",31:"7_0"}]
	var now := 0
	for run in RUNS:
		var point := Vector2(rng.randi_range(0,9000),rng.randi_range(0,9000))
		var direction := rng.randi_range(0,7)
		expect(Posture.sit(point,direction,run*37),PostureOld.script_sit(point,direction,run*37),"sit")
		var command:int = [45016,45020,50007][rng.randi_range(0,2)]
		var id := rng.randi_range(0,6)
		var body:PackedByteArray
		if command==50007:
			body = Proto.encode("g2_c_sprite_change_action",{1:id,2:rng.randi_range(0,7),3:rng.randi_range(0,900),
				4:rng.randi_range(0,900),5:rng.randi_range(0,10)})
		else:
			body = Proto.encode("g2_c_blink_to_position" if command==45016 else "g2_c_fly_to_position",
				{1:id,2:rng.randi_range(0,900),3:rng.randi_range(0,900),4:[0.5,INF,1.25][rng.randi_range(0,2)],5:rng.randi_range(0,7)})
		var peers := {1:{},2:{}}
		var monsters := {3:{},4:{}}
		expect(Posture.read(command,body,5,peers,monsters),PostureOld.script_read(command,body,5,peers,monsters),"posture %d"%command)
		var list = Proto.parse(PackedStringArray(["*g2_c_show_debug_object"]),{1:[]},marks_body(rng))
		var marks := Marks.new()
		marks.receive(marks_body(rng))
		if list:
			var drawn := Marks.new()
			drawn.pending.append_array(MarksOld.script_marks(list))
			var native := Marks.new()
			native.pending.append_array(KtmSceneEvents.new().marks(list).map(func(mark):
				return {"point":Vector2(mark[0],mark[1]),"size":mark[2],"seconds":mark[3]}))
			expect(str(native.take()),str(drawn.take()),"marks")
		var intent := {"action":["rank","find","location","info","equipment","other"][rng.randi_range(0,5)],
			"type":rng.randi_range(0,9),"page":rng.randi_range(0,4),"role":rng.randi_range(1,99),
			"name":["Abc","Tiểu Long","😀x",""][rng.randi_range(0,3)]}
		expect(OtherRoles.request(intent,77),OtherRolesOld.script_request(intent,77),"lookup")
		var code:int = [50065,50066,50099,50076,111][rng.randi_range(0,4)]
		var reply := PackedByteArray()
		match code:
			50066,50099:
				reply = Proto.encode("role_data_mini",{1:rng.randi_range(0,5),2:rng.randi_range(0,1)*rng.randi_range(1,9)})
			111:
				reply = Proto.encode("role_data",{1:rng.randi_range(-1,3),2:"Tên"})
			50076:
				reply = Proto.encode("ranking",{2:rng.randi_range(0,3)})
		var people := []
		var tips := []
		var listed := []
		var notes := []
		OtherRoles.receive(code,reply,people,tips)
		OtherRolesOld.script_receive(code,reply,listed,notes)
		expect([people,tips],[listed,notes],"people %d"%code)
		now += rng.randi_range(0,900)
		var change := {}
		if rng.randi_range(0,2)==0:
			change.keys = "k%d"%rng.randi_range(0,9)
		if rng.randi_range(0,2)==0:
			change.aura = ["%d_%d"%[rng.randi_range(-1,9),rng.randi_range(0,2)],"x","5_1_2"][rng.randi_range(0,2)]
		tested.change(change,roles[0],now)
		plain.change(change,roles[1],now)
		expect(tested.due(roles[0],now),plain.due(roles[1],now),"hotkeys due")
		if rng.randi_range(0,4)==0:
			expect(tested.toggle(roles[0]),plain.toggle(roles[1]),"hotkeys toggle")
		if rng.randi_range(0,40)==0:
			tested.clear()
			plain.clear()
		expect(roles[0],roles[1],"hotkeys role")
		var name:String = EntityOld.POINTS.keys()[rng.randi_range(0,EntityOld.POINTS.size()-1)] if rng.randi_range(0,5) else "other"
		var fields := {}
		for tag in range(1,8):
			fields[tag] = rng.randi_range(-9,9000)
		expect(Entity.positions(name,fields),EntityOld.script_positions(name,fields),"positions")
		var item := {14:{3:"Thợ"} if rng.randi_range(0,1) else {1:2}} if rng.randi_range(0,3) else {14:null}
		expect(Entity.creator(item),EntityOld.script_creator(item),"creator")
		var skill := {3:rng.randi_range(-1,300),4:rng.randi_range(0,9000),5:rng.randi_range(0,5000),6:rng.randi_range(-5,300)}
		var ticks := rng.randi_range(0,20000)
		expect(Entity.level(skill),EntityOld.script_level(skill),"skill level")
		expect(Entity.cooling(skill,ticks),EntityOld.script_cooling(skill,ticks),"skill cooling")
		var record := {1:rng.randi_range(-500,99999)}
		expect(Entity.reputation(record),EntityOld.script_reputation(record),"reputation")
		var team := {3:range(rng.randi_range(0,6))} if rng.randi_range(0,3) else {3:null}
		expect(Entity.members(team),EntityOld.script_members(team),"members")
	if failures:
		print("FAIL scene_events %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS scene_events %s %d checks"%[mode,checks])
	quit()
