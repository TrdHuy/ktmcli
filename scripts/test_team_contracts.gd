extends SceneTree

const Proto = preload("res://src/infra/network/driver/proto.gd")
const Entity = preload("res://src/infra/network/driver/entity.gd")
const Boards = preload("res://src/infra/network/driver/boards.gd")
const Abilities = preload("res://src/infra/network/driver/abilities.gd")

func _initialize():
	var team = Proto.decode("team_info",Proto.encode("team_info",{1:7,2:8,3:[{2:8},{2:9}]}))
	assert(Entity.members(team)==2)
	var original := {1:7,2:"A",3:{8:"One",9:"Two"},4:638000000000000000,5:1,6:2,7:3,8:4,9:true,10:638000000000000010,11:638000000000000020}
	var packet := PackedByteArray()
	Proto.append_value(packet,1,"team_battle_info",original)
	var row:Dictionary = Boards.decode(26,packet)[1][0]
	var copy := Boards.clone_team(row)
	assert(copy==original and not is_same(row,copy))
	copy[5] += 1
	copy[3][9] = "Three"
	assert(row[5]==1 and row[3][9]=="Three")
	assert(Boards.RoundState.values()==[0,1,2,3])
	for state in Boards.RoundState.values():
		var match_row := {1:"A",2:"B",3:state,4:2,5:1}
		var data := {1:[{1:1,2:"A",3:52,4:3,5:4,6:32,7:2}],2:3,3:[match_row],4:1}
		assert(Boards.decode(50081,Proto.encode(Boards.TYPES[50081],data))==data)
	var start := 638000000000000000
	var raw := Proto.encode("g2_c_skill_cooldown",{1:9,2:start,3:10})
	var change = Proto.decode("g2_c_skill_cooldown",raw)
	assert(not Entity.cooldown_over(change,start+9))
	assert(Entity.cooldown_over(change,start+10))
	var role := {28:[{2:8},{2:9}]}
	assert(Abilities.update(role,45011,raw))
	assert(role[28]==[{2:8},{2:9,4:start,5:10}])
	print("PASS team models, round states, clone semantics and cooldown boundary")
	quit()
