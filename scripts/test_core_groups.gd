extends SceneTree

const Driver = preload("res://infra/network/driver/session.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const Frames = preload("res://tests/social_wire.gd")

class Sink extends Driver:
	var frames := []
	func write_frame(packet:PackedByteArray) -> Error:
		frames.append(packet)
		return OK

func _initialize():
	verify.call_deferred()

func rows(kind:String,items:Array) -> PackedByteArray:
	var data := PackedByteArray()
	for item in items:
		var encoded := Proto.encode(kind,item)
		data.append(10)
		data.append_array(Proto.varint(encoded.size()))
		data.append_array(encoded)
	return data

func verify():
	var d := Sink.new()
	d.active = true
	d.role_id = 9
	d.character = {1:9,6:24,7:300,8:11,34:4,35:9,38:2,39:1}
	Frames.family(d)
	Frames.guild(d,root,preload("res://ui/guild.gd"))
	d.mail.clear()
	d.family.clear()
	d.guild.clear()
	mail(d.mail)
	family(d.family)
	guild(d.guild)
	assert(not d.frames)
	d.drop()
	assert(not d.mail.letters and not d.family.roster and not d.guild.info)
	assert(not d.mail.snapshot() and not d.guild.snapshot() and not d.family.snapshot())
	# A delayed reply from the old session must not revive the core caches.
	assert(not d.mail.request({"action":"read","id":7},9))
	assert(d.mail.receive(366,Proto.encode("mail_data",{1:7}))=="Không tìm thấy dữ liệu thư!")
	d.guild.receive(50108,"999".to_utf8_buffer(),{1:9,6:24,38:1},[])
	d.family.receive(50089,"9:2".to_utf8_buffer())
	assert(not d.mail.snapshot() and not d.guild.snapshot() and not d.family.snapshot())
	d.family.receive(50092,Proto.encode("family",{1:40}))
	assert(d.family.snapshot().data[1]==40)
	assert(not d.frames)
	d.free()
	preload("res://tests/family_ui.gd").run(root,preload("res://ui/family.gd"),preload("res://infra/network/driver/core_family.gd"),Proto)
	preload("res://tests/guild_ui.gd").run(root,preload("res://ui/guild.gd"),preload("res://infra/network/driver/core_guild.gd"),Proto)
	print("PASS groups driver ",ProjectSettings.get_setting("ktmcore/groups","script"))
	quit()

func mail(box):
	var ref := preload("res://infra/network/driver/mail.gd").new()
	var data := rows("mail_data",[{1:7,10:0},{1:3},{1:7,10:1,13:44,14:12}])
	var read := Proto.encode("mail_data",{1:7,12:"Hà",15:[{1:2,2:9,9:2}]})
	for entry in [[365,data],[366,read],[365,data],[366,read],[367,"-100:9:7"],[367,"-125:9:7"],
		[368,"9:7:-101"],[367,"1:a:7"],[367,"1:9:7"],[368,"9:7:1"],[366,read],[367,"1:9:7"],[365,data]]:
		for action in ["list","read","claim","delete"]:
			var intent := {"action":action,"id":7,"refresh":true}
			assert(box.request(intent,9)==ref.request(intent,9))
		var bytes:PackedByteArray = entry[1].to_utf8_buffer() if entry[1] is String else entry[1]
		assert(box.receive(entry[0],bytes)==ref.receive(entry[0],bytes))
		assert(box.snapshot()==ref.snapshot() and not box.snapshot())
	box.receive(365,data)
	box.receive(366,read)
	var first:Dictionary = box.snapshot()
	assert(first.open and first.selected==7 and first.detail)
	assert(box.request({"action":"list"},9)==[365,"9"])
	box.receive(365,data)
	assert(box.snapshot().selected==0)
	box.clear()
	assert(not box.request({"action":"delete","id":7},9) and first.letters.size()==2)
	box.receive(365,data)

func family(book):
	var listing := rows("family_info",[{1:2,7:1},{1:4,7:30}])
	book.receive(50085,listing)
	assert(book.snapshot().rows.size()==2)
	book.receive(50085,PackedByteArray())
	assert(not book.snapshot() and book.request({"action":"join","id":2},9,0,[])==[50083,"9:2"])
	assert(not book.request({"action":"join","id":4},9,0,[]))
	assert(not book.request({"action":"close"},9,0,[]))
	assert(not book.listing and not book.choices)
	assert(not book.request({"action":"join","id":2},9,0,[]))
	var roster := Proto.encode("family",{1:11,7:[{1:9,2:"An"}],9:[{2:10}]})
	book.receive(50092,roster)
	var old:Dictionary = book.snapshot()
	book.receive(50092,Proto.encode("family",{1:12}))
	assert(not book.snapshot() and old.data[1]==11)
	for item in [[50089,"9:1"],[50090,"200:10:Hà:1:2:3:4:5"],[50084,"1:10"]]:
		book.receive(item[0],item[1].to_utf8_buffer())
		assert(book.snapshot().update==item[0])
	assert(old.data[7][0][4]==0 and book.roster[7][0][4]==1 and not book.roster[9])
	book.receive(50087,Proto.encode("change_slogen_family",{1:11,2:"An"}))
	assert(book.snapshot().data[5]=="An")
	book.receive(50084,"bad".to_utf8_buffer())
	assert(not book.snapshot())

func guild(book):
	var role := {1:9,6:24,38:1}
	book.receive(50101,Proto.encode("guild_infomation",{1:24,8:45,10:70}),role,[])
	var before:Dictionary = book.snapshot()
	for item in [[50113,"80:1"],[50120,"62:1"],[50114,Proto.encode("guild_change_slogan",{1:24,2:"Hà"})]]:
		var bytes:PackedByteArray = item[1].to_utf8_buffer() if item[1] is String else item[1]
		book.receive(item[0],bytes,role,[])
		assert(book.snapshot().update)
	assert(before.info[8]==45 and book.info[8]==80 and book.info[10]==62 and book.info[11]=="Hà")
	book.receive(50108,"100".to_utf8_buffer(),role,[])
	assert(book.snapshot()=={"donated":100})
	book.receive(50102,Proto.encode("guild_member_data",{3:1,4:3}),role,[])
	assert(book.snapshot().rank==1)
	assert(book.receive(50103,"2".to_utf8_buffer(),role,[])==[50102,"9:24:1"])
	assert(book.snapshot().hide_members and not book.members and role[38]==2)
	assert(book.request({"action":"land"},role,[])==[50109,"24"])
	var land := Proto.encode("territory_info",{1:3,2:[{2:8},{2:10},{2:8,8:1}]})
	book.receive(50109,land,role,[])
	assert(book.snapshot().land.rows.size()==2 and book.territories[8][8]==1)
	assert(book.receive(50110,PackedByteArray(),role,[])==[50109,"24"])
	book.request({"action":"leave_land"},role,[])
	book.receive(50109,land,role,[])
	assert(not book.snapshot() and not book.opened and not book.territories)
	book.receive(50105,Proto.encode("guild_vote_info",{6:3,7:1}),role,[])
	assert(book.snapshot().board.total==3)
	assert(book.receive(50107,PackedByteArray(),role,[])==[50105,"9:24:1"])
	book.request({"action":"leave_board"},role,[])
	assert(not book.receive(50107,PackedByteArray(),role,[]))
	book.receive(50106,Proto.encode("office_rank_info",{1:9}),role,[])
	assert(book.snapshot().board.mode=="offices")
	book.receive(50115,Proto.encode("guild_share_info",{1:3,2:2}),role,[])
	assert(book.snapshot().board.page==2 and book.directory.total==3)
	book.receive(50102,Proto.encode("guild_member_data",{3:1,4:2}),role,[])
	assert(book.snapshot().members[4]==2)
	assert(book.request({"action":"leave_list"},role,[])==[50101,"9:24"])
	assert(not book.receive(50104,"1".to_utf8_buffer(),role,[]))
	assert(not book.snapshot() and not book.members and role[6]==0 and role[38]==0)
	book.clear()
	book.receive(50108,"99".to_utf8_buffer(),role,[])
	assert(not book.snapshot() and not book.directory)
	assert(book.receive(50100,"0:33:x".to_utf8_buffer(),role,[])==[50101,"9:33"])
	assert(role[6]==33 and role[38]==1)
	book.receive(50101,Proto.encode("guild_infomation",{1:33}),role,[])
