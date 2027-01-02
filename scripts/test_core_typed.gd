extends SceneTree
const Proto = preload("res://src/infra/network/proto.gd")
const ProtoOld = preload("../out/baseline/infra/network/driver/proto.gd")

func _initialize():
	for sample in [
		["skill_result",{1:4,2:2,3:1,4:1,5:999}],
		["goods_data",{1:13,2:777,14:{5:"Đá",7:"mẫu"}}],
		["role_data",{1:8,2:"A",27:[{1:4,2:555}],28:[{2:42,3:1}]}],
		["activity_icon_state_data",{1:{2:1,3:0}}],
		["team_battle_info",{1:1,3:{2:"M"},4:621355968000000000}]]:
		var name_:String = sample[0]
		var data:Dictionary = sample[1]
		var raw := ProtoOld.script_encode(name_,data)
		assert(Proto.encode(name_,data)==raw)
		var decoded = Proto.decode(name_,raw)
		if name_=="role_data":
			# Số cấp đang mượn (KiemTheMobile#517) là trường mới, bản cũ không biết.
			for skill in decoded[28]:
				assert(skill[9]==0)
				skill.erase(9)
		assert(decoded==ProtoOld.script_decode(name_,raw))
		assert(Proto.codec().encode_message(name_,data)==raw)
		data["display_only"] = true
		assert(Proto.encode(name_,data)==raw)
	assert(Proto.decode("line_data","08010802".hex_decode(),[1])[1]==2)
	assert(Proto.decode("line_data","0802980601".hex_decode(),[1])[1]==2)
	for bad in ["120461","080180","0a00","0801ff",""]:
		assert(Proto.decode("line_data",bad.hex_decode(),[1])==null)
	print("PASS typed ","native")
	quit()
