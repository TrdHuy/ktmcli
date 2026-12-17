extends SceneTree

const Driver = preload("res://infra/network/driver/session.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const Frame = preload("res://tests/social_wire.gd")

class Sink extends Driver:
	var sent := []
	func write_frame(payload:PackedByteArray) -> Error:
		Wire.mask_range(payload,0,payload.size(),Wire.MASK)
		sent.append([payload.decode_u16(4),payload.slice(11)])
		return OK

func _initialize():
	var d := Sink.new()
	d.active = true
	d.role_id = 9
	d.character = {1:9}
	d.lua_dialog.catalog = {"82":{"Name":"Quà"}}
	d.population.residents[7] = {3:"Sứ giả"}
	var npc := {1:19,2:7,3:"Chào",4:{2:"Đi",5:"Đợi"},7:{42:"Thử",3:"phụ"}}
	var item := {1:19,2:82,3:1204,4:"Chọn",5:{3:"Ẩn"},6:[{1:37,2:2},{1:45,2:3,3:1}],7:true,8:{5:"Thử"}}
	var body := Proto.encode("g2_c_lua_npcdialog",npc).compress(FileAccess.COMPRESSION_DEFLATE)
	var reward := Proto.encode("g2_c_lua_item_dialog",item)
	d.ingest(Frame.frame(50005,body))
	d.ingest(Frame.frame(50136,PackedByteArray([8,1])))
	d.ingest(Frame.frame(50030,Proto.encode("g2_c_lua_item_dialog",item.merged({2:999},true))))
	d.ingest(Frame.frame(50005,PackedByteArray([255])))
	var view:Dictionary = d.take_dialog()
	assert(view.title=="Sứ giả" and view.choices==npc[4] and not d.take_dialog())
	view.choices.clear()
	var answer := {"id":19,"npc":7,"choice":5}
	assert(d.reply_dialog(answer) and d.sent.size()==1)
	assert(d.sent.pop_front()==[50006,Proto.encode("c2_g_lua_npcdialog",{1:19,2:7,3:5,4:null,5:npc[7]})])
	for wrong in [{"npc":6},{"id":20},{"choice":3},{"item_id":82}]:
		assert(d.reply_dialog(answer.merged(wrong,true)) and not d.sent)
	d.ingest(Frame.frame(50005,body)+Frame.frame(50030,reward))
	view = d.take_dialog()
	assert(view.title=="Quà" and view.selectable and not view.choices and view.items.size()==2)
	assert(not d.reply_bytes(answer))
	var selected := {"id":19,"npc":0,"item_id":82,"db_id":1204,"item":1}
	for wrong in [{"db_id":1205},{"item_id":83},{"item":2},{"item":-1},{"npc":7}]:
		assert(d.reply_dialog(selected.merged(wrong,true)) and not d.sent)
	assert(d.reply_dialog(selected) and d.sent.size()==1)
	assert(d.sent.pop_front()==[50031,Proto.encode("c2_g_lua_item_dialog",{1:19,2:82,3:1204,4:0,5:item[6][1],6:item[8]})])
	d.ingest(Frame.frame(50033,PackedByteArray()))
	assert(d.take_dialog()=={"close":true} and not d.take_dialog() and not d.reply_bytes(selected))
	d.ingest(Frame.frame(50005,body))
	d.map_change(Proto.encode("scmap_change",{1:9,3:7,4:110,5:130,7:-1}))
	assert(not d.take_dialog() and not d.reply_bytes(answer))
	# An undecodable map change closes the revival frame and is announced.
	d.tips.clear()
	d.revival = {}
	d.map_change(PackedByteArray([255]))
	assert(d.tips==["Không thể chuyển bản đồ do dữ liệu truyền về bị lỗi!"] and d.revival=={"close":true})
	d.tips.clear()
	d.dialog_frame(50030,reward)
	d.drop()
	assert(not d.take_dialog() and not d.reply_bytes(selected) and not d.sent)
	d.free()
	print("PASS lua dialog driver ",ProjectSettings.get_setting("ktmcore/dialog","script"))
	quit()
