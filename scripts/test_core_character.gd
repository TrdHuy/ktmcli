extends SceneTree

# Character updates from ktmcore state/updates against the GDScript originals:
# funds, experience, stamina, portraits, professions, life and mana, relocation,
# life refresh and monster health, on seeded payloads and shared rows.
const Proto = preload("res://src/infra/network/driver/proto.gd")
const Updates = preload("res://src/infra/network/driver/updates.gd")
const UpdatesOld = preload("../out/baseline/infra/network/driver/updates.gd")
const SceneUpdates = preload("res://src/infra/network/driver/scene_updates.gd")
const SceneUpdatesOld = preload("../out/baseline/infra/network/driver/scene_updates.gd")
const Identity = preload("res://src/infra/network/driver/identity.gd")
const IdentityOld = preload("../out/baseline/infra/network/driver/identity.gd")
const RUNS := 4000

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("character %s: %s != %s"%[label,actual,expected])

func number(rng:RandomNumberGenerator) -> String:
	match rng.randi_range(0,9):
		0: return " %d "%rng.randi_range(-5,5)
		1: return "x"
		2: return "2147483648"
		3: return ""
		4: return "+%d"%rng.randi_range(0,9)
	return str(rng.randi_range(-3,4000))

func scene(rng:RandomNumberGenerator) -> Array:
	var player := {1:5,2:"Tôi",5:rng.randi_range(1,9),7:rng.randi_range(0,500),9:rng.randi_range(0,900),
		15:2,13:100,14:200,16:50,17:90,18:10,19:20,20:3,21:4,22:rng.randi_range(0,9),23:rng.randi_range(0,9),
		24:1,32:rng.randi_range(0,9),40:rng.randi_range(0,9),44:0,"name":"local",
		56:{1:{1:1,2:3,3:4},2:{1:2,2:0,3:0}} if rng.randi_range(0,3) else null}
	if rng.randi_range(0,5)==0:
		player.erase(41)
	else:
		player[41] = rng.randi_range(0,500)
	var peers := {6:{1:6,13:1,14:1,15:0,16:9,17:9,24:3},7:{1:7,13:2,14:2,15:1,16:8,17:8,24:0}}
	var bots := {8:{1:8,13:5,14:5,15:3,16:1,17:1}}
	var monsters := {}
	var live := {}
	for id in [11,12,13]:
		monsters[id] = {1:id,9:rng.randi_range(0,3),10:rng.randi_range(5,9)}
		match rng.randi_range(0,2):
			0: live[id] = monsters[id]
			1: live[id] = monsters[id].duplicate()
	return [player,peers,bots,monsters,live]

# Two copies with the same sharing between visible and network rows.
func twin(rows:Array) -> Array:
	var copy:Array = SceneUpdatesOld.copies(rows[0],rows[1],rows[3],rows[4])
	return [copy[0],copy[1],rows[2].duplicate(true),copy[2],copy[3]]

func shared(rows:Array) -> Array:
	return rows[4].keys().filter(func(id): return is_same(rows[4][id],rows[3].get(id)))

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 141
	for run in RUNS:
		var a := scene(rng)
		var b := twin(a)
		var command:int = [138,170,141,50055,50056,50057,166,1][rng.randi_range(0,7)]
		var body:PackedByteArray
		if command==166:
			body = Proto.encode("sprite_life_change_data",{1:[5,6,7,9,0][rng.randi_range(0,4)],2:rng.randi_range(0,99),
				3:rng.randi_range(0,99),4:rng.randi_range(0,99),5:rng.randi_range(0,99),6:rng.randi_range(0,99),7:rng.randi_range(0,99)})
		else:
			var parts := []
			for i in rng.randi_range(1,5):
				parts.append(number(rng))
			if rng.randi_range(0,1):
				parts[0] = str([5,6,7,1,2][rng.randi_range(0,4)])
			body = ":".join(parts).to_utf8_buffer()
		var seen := []
		var noted := []
		expect(Updates.apply(command,body,a[0],a[1],seen),UpdatesOld.script_apply(command,body,b[0],b[1],noted),"apply %d"%command)
		expect([a[0],a[1],seen],[b[0],b[1],noted],"rows %d"%command)
		var place := ":".join([str([5,6,8,9,0][rng.randi_range(0,4)]),number(rng),number(rng),number(rng)]).to_utf8_buffer()
		expect(SceneUpdates.relocate(place,5,a[0],a[1],a[2]),SceneUpdatesOld.script_relocate(place,5,b[0],b[1],b[2]),"relocate")
		expect(a.slice(0,3),b.slice(0,3),"relocated rows")
		var relife := Proto.encode("sprite_relife_data",{1:[5,6,11,12,13,14,0][rng.randi_range(0,6)],5:rng.randi_range(0,9),
			6:rng.randi_range(0,9),7:rng.randi_range(0,9)})
		expect(SceneUpdates.refresh(relife,5,a[0],a[1],a[3],a[4]),SceneUpdatesOld.script_refresh(relife,5,b[0],b[1],b[3],b[4]),"refresh")
		expect([a,shared(a)],[b,shared(b)],"refreshed rows")
		var tested := Identity.new()
		var plain := IdentityOld.new()
		for honors in [tested,plain]:
			honors.catalog = {"3":{},"4":{},"x":{}}
		var code:int = [50003,50067,50068,50069,50070,50122,50133,50130,50131,213][rng.randi_range(0,9)]
		var packet:PackedByteArray
		var who:int = [5,6,11,9,0][rng.randi_range(0,4)]
		match code:
			50003: packet = Proto.encode("role_faction_changed",{1:who,2:rng.randi_range(0,9),3:rng.randi_range(0,4)})
			50067: packet = Proto.encode("g2_c_role_title_changed",{1:who,2:"Danh %d"%run,3:"Bang"})
			50068: packet = Proto.encode("g2_c_role_name_changed",{1:who,2:"Tên %d"%run})
			50069: packet = Proto.encode("repute_info",{1:rng.randi_range(1,3),2:rng.randi_range(0,9),3:rng.randi_range(0,9)})
			_:
				var parts := [str(who) if code!=50131 else ["1","-1","0"][rng.randi_range(0,2)]]
				for i in rng.randi_range(1,6):
					parts.append([number(rng),"3","4","99999999999","007"][rng.randi_range(0,4)])
				packet = ":".join(parts).to_utf8_buffer()
		if rng.randi_range(0,1):
			a[0][59] = [{1:1,2:0,3:0},{1:2,2:5,3:5}]
			b[0][59] = [{1:1,2:0,3:0},{1:2,2:5,3:5}]
		if rng.randi_range(0,2)==0:
			a[0][63] = [3]
			b[0][63] = [3]
		var held = a[0].get(59)
		expect(tested.apply(code,packet,a[0],a[1],a[3]),plain.script_apply(code,packet,b[0],b[1],b[3]),"identity %d"%code)
		expect([a[0],a[1],a[3]],[b[0],b[1],b[3]],"identity rows %d"%code)
		if held!=null:
			expect(is_same(a[0].get(59),held),true,"repute list kept")
		var id:int = [11,12,13,14][rng.randi_range(0,3)]
		var hp := rng.randi_range(0,3)
		var limit := rng.randi_range(-1,9)
		if a[3].has(id):
			expect(SceneUpdates.monster_health(a[3],a[4],id,hp,limit),SceneUpdatesOld.script_monster_health(b[3],b[4],id,hp,limit),"health")
			expect([a,shared(a)],[b,shared(b)],"health rows")
		var dead:PackedByteArray = [str(who),str(id)," 6 ","6:1","-5","x","2147483648"][rng.randi_range(0,6)].to_utf8_buffer()
		expect(SceneUpdates.fall(dead,a[0],a[1],a[2]),SceneUpdatesOld.script_fall(dead.get_string_from_utf8(),b[0],b[1],b[2]),"fall")
		expect(a.slice(0,3),b.slice(0,3),"fallen rows")
	if failures:
		print("FAIL character %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS character %s %d checks"%[mode,checks])
	quit()
