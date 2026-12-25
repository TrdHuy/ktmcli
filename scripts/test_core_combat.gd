extends SceneTree

const Results = preload("res://src/infra/network/driver/results.gd")
const Abilities = preload("res://src/infra/network/driver/abilities.gd")
const Proto = preload("res://src/infra/network/driver/proto.gd")
const Layouts = preload("res://src/infra/network/driver/layouts.gd")

func _initialize():
	var combat = ClassDB.instantiate(&"KtmCombat")
	var codec = ClassDB.instantiate(&"KtmProtobufCodec")
	var types := Layouts.TYPES.duplicate()
	var initial := Layouts.INITIAL.duplicate(true)
	types["batch"] = "*skill_result"
	initial["batch"] = {1:[]}
	types["skills"] = "int *skill_data"
	initial["skills"] = {1:0,2:null}
	assert(codec.configure(types,initial))
	for source in [1,2]:
		for target in range(1,8):
			for kind in [0,1]:
				var row := {1:source,2:target,3:kind,4:3,5:10}
				var body := Proto.encode("skill_result",row)
				var single = codec.decode_message("skill_result",body,[2,3])
				assert(([single] if single!=null else []) == Results.decode(45014,body))
				var batch = codec.encode_message("batch",{1:[row,row]})
				assert(codec.decode_message("batch",batch,[])[1] == Results.decode(45022,batch))
				var before := [{1:1,16:8},{2:{},5:{}},{3:{},5:{}},{4:{}}]
				var after := before.duplicate(true)
				assert(Results.apply(row,before[0],before[1],before[2],before[3]) == combat.hit(row,after[0],after[1],after[2],after[3]))
				assert(before == after)
	var resident_base: int = Abilities.new().get_script().get_script_constant_map().get("NPC_BASE",0)
	for target in [1,2,3,4,5,6,7,resident_base+6]:
		for state in [-1,0,1,2]:
			var entries := [{1:3,8:50},{1:2,2:23},{1:2,2:21}]
			var before := [{36:entries},{3:{},5:{}},{4:{}},{2:{},5:{}},{6:{"sample":7}}]
			var after := before.duplicate(true)
			var body := Proto.encode("g2_c_sprite_buff",{1:target,2:2,4:3000000000,5:500,6:1,7:state,8:"Thử"})
			var event = codec.decode_message("g2_c_sprite_buff",body,[1,2])
			assert(Abilities.buff(body,1,before[0],before[1],before[2],before[3],before[4]) == combat.buff(event,1,after[0],after[1],after[2],after[3],after[4],resident_base))
			assert(before == after)
	for id in [2,3,4]:
		var before := {28:[{2:2,4:50,5:60},{2:2,4:15,5:20},{2:3,4:10,5:0}]}
		var after := before.duplicate(true)
		var body := Proto.encode("g2_c_skill_cooldown",{1:id,2:20000,3:400})
		var change = codec.decode_message("g2_c_skill_cooldown",body,[1])
		assert(Abilities.update(before,45011,body) == combat.cooldown(after,change))
		assert(before == after)
		for exclusions in ["2: +3 :?","3",""]:
			assert(Abilities.update(before,45024,exclusions.to_utf8_buffer()) == combat.reset(after,exclusions))
			assert(before == after)
	for skills in [{1:10,2:[{1:1,2:3}]},{1:9}]:
		var body = codec.encode_message("skills",skills)
		var before := {1:1}
		assert(Abilities.update(before,45000,body))
		var decoded = codec.decode_message("skills",body,[])
		assert(before == {1:1,49:decoded[1],28:decoded[2]})
	duel_parity(combat)
	print("PASS core combat parity")
	quit()

func duel_parity(combat):
	const Duel = preload("res://src/infra/network/driver/duel.gd")
	var original := Duel.new()
	for playing in [false,true]:
		for code in [50139,50034,50053,50036,50037,50054,0]:
			for text in ["1:2","1:3","1:-3","-1:0:Thử","1:3:Thử","2:X","s:","", "1:2147483648"]:
				var prompts := []
				var tips := []
				original.receive(code,text,prompts,tips,1,playing)
				var notice = combat.receive(code,text,1,playing)
				assert(combat.duel_state() == [original.opponent, original.hostile])
				assert(notice.is_empty() == (prompts.is_empty() and tips.is_empty()))
				if prompts:
					assert(prompts[0].duel == notice[0] and prompts[0][4].contains(notice[1]))
				if tips:
					assert(tips[0].contains(notice[1]))
				assert(original.take_result() == combat.take_result())
			assert(original.take_attackers() == combat.take_attackers())
	for peers in [{},{1:true}]:
		for data in [{"role":1},{"role":1,"accepted":false},{"role":1,"accepted":true}]:
			assert(original.request(data,peers,[]) == combat.request(1,data.get("accepted"),peers.has(1)))
