extends SceneTree

const Core = preload("res://game/draw_core.gd")
const Draw = preload("res://game/prize_draw.gd")
const Prayer = preload("res://game/prayer.gd")
const Proto = preload("res://infra/network/driver/proto.gd")

class Capture extends "res://infra/network/driver/session.gd":
	var frames := []
	func write_frame(packet:PackedByteArray) -> Error:
		frames.append(packet)
		return OK

func _initialize():
	await process_frame
	assert((Core.create()!=null)==(Core.mode!="script"))
	preload("res://tests/activity_results.gd").run(Capture,preload("res://tests/social_wire.gd"),Prayer)
	preload("res://tests/prize_draw.gd").run(root,Draw,preload("res://ui/prize_draw.gd"),
		preload("res://infra/network/session.gd"))
	prayers()
	board()
	assert(Core.mismatches==0)
	print("PASS draw ",Core.mode)
	quit()

func prayers():
	var spin := Prayer.new()
	spin.apply({"action":0,"key":"1_3"},20)
	assert(spin.target==164 and spin.selected==3)
	for fps in [15,30,60,120]:
		for slot in range(1,6):
			spin.apply({"action":1,"rounds":3,"stop":slot,"key":"1_2_0_0_0"},51)
			for i in fps*40:
				spin.step(1.0/fps)
				if not spin.rolling:
					break
			assert(not spin.rolling and spin.angle()==(slot-1)*72+51)
	spin.apply({"action":1,"rounds":4,"stop":1,"key":"1"},20)
	spin.step(0.1)
	spin.rolling = false
	spin.apply({"action":2,"key":""},20)
	assert(not spin.rolling and spin.angle()==0)
	var record := {"Result":"1","PrayWord":"A","PrayThing":"B",
		"Items":[{"Key":"7","Value":2},{"Key":"8","Value":3}],"Buffs":[{"Key":"2","Value":1}]}
	var details := Prayer.describe({"key":"1"},[record],{"2":{"Name":"Tuyết"}},
		{"7":{"Name":"Ngọc","Series":"3"}},{"Icon/EquipIcon1.unity3d/hoicham":[2,3]})
	assert(details.buffs=="Tuyết (Cấp 1)" and details.awards.size()==1)
	assert(details.awards[0].source[13]==3 and details.awards[0].icon==[2,3])

func board():
	var draw := Draw.new()
	var items := {"106":{"Name":"Đá"}}
	var rows := []
	for i in 28:
		rows.append({1:106,2:i+1,3:2})
	var bytes := Proto.encode("g2_c_lucky_circle",{1:rows,2:-1,3:[0]})
	assert(draw.receive(Proto.decode("g2_c_lucky_circle",bytes),items,3))
	assert(not Draw.new().request(1,1))
	for method in [1,2,3]:
		for target in 28:
			draw.rows[target].icon = [target,9]
			assert(draw.request(1,method).method==method and not draw.request(1,method))
			assert(draw.receive({2:target,3:[1,2]},items,method+2))
			assert(not draw.request(2,method))
			for i in 28*(method+2)+target:
				assert(draw.step(1.0))
			assert(draw.index==target and draw.claim)
			assert(draw.request(2,method).action==2)
			assert(draw.receive({2:target,3:[2]},items,3))
			assert(draw.history.back().icon==[target,9])
	assert(draw.history.size()==84)
	assert(not draw.receive({1:[],2:0,3:[0]},items,3))
	assert(draw.warning and not draw.receive({2:0,3:[1,-1]},items,3))
