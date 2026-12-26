extends SceneTree

# Máy chủ gửi nhiều gói trước khi trả lời 106: lúc đăng nhập, nối lại, đổi nhân vật và trong lúc tải bản đồ.
# Client phải áp dụng đủ, đúng thứ tự, và không để gói của lượt trước lọt sang lượt sau.
#
# Thấy rõ nhất ở bảng Kỹ Năng. Gói 104 lấy danh sách chiêu từ cơ sở dữ liệu, nơi không lưu CanStudy và cấp cộng thêm.
# ProcessStartPlayGameCmd gửi danh sách đủ ở gói 45000 rồi mới trả lời 106. Mất gói đó thì không còn nút cộng, trừ điểm.

const Driver = preload("res://src/infra/network/driver.gd")
const Codec = preload("res://src/infra/network/proto.gd")
const Frames = preload("res://tests/social_wire.gd")
const SkillTree = preload("res://src/game/skill_tree.gd")
const LEARNT := [69,70,59,60]
const FACTION := {"Name":"Đường Môn","Elemental":2,"Subs":{"1":{"ID":1,"Name":"Hãm Tĩnh","SkillIDs":[69,70]},
	"2":{"ID":2,"Name":"Tụ Tiễn","SkillIDs":[59,60]}}}

static func rows(ready:bool) -> Array:
	return LEARNT.map(func(id): return {2:id,3:0,6:2 if ready else 0,7:ready})

# KeyValuePair<int, List<SkillData>>
static func skills(points:int) -> PackedByteArray:
	var body := PackedByteArray([8])
	body.append_array(Codec.varint(points))
	for row in rows(true):
		var item:PackedByteArray = Codec.encode("skill_data",row)
		body.append(18)
		body.append_array(Codec.varint(item.size()))
		body.append_array(item)
	return Frames.frame(45000,body)

static func health(role:int,hp:int) -> PackedByteArray:
	return Frames.frame(166,Codec.encode("sprite_life_change_data",{1:role,2:hp,5:50}))

static func goods(role:int,id:int) -> PackedByteArray:
	return Frames.frame(130,Codec.encode("add_goods_data",{1:role,2:id,3:21,5:1,7:0,8:id-100,9:"1900-01-01 12$00$00"}))

static func chat(text:String) -> PackedByteArray:
	return Frames.frame(159,Codec.encode("sprite_chat",{1:"Bình",2:"",3:text,4:0}))

class Server:
	var link := TCPServer.new()
	var peer:StreamPeerTCP
	var bytes := PackedByteArray()
	var map := 6
	var points := 14
	var learnt := []
	# Gói gửi trước trả lời 106, ngay sau trả lời 106, và dính liền sau trả lời đổi bản đồ.
	var before := []
	var after := []
	var trailing := []
	var split := false
	var moves := []

	func put(list:Array):
		var data := PackedByteArray()
		for item in list:
			data.append_array(item)
		peer.put_data(data)

	func tick():
		if link.is_connection_available():
			peer = link.take_connection()
			peer.set_no_delay(true)
			bytes.clear()
		if not peer:
			return
		peer.poll()
		if peer.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
			peer = null
			return
		if peer.get_available_bytes()>0:
			bytes.append_array(peer.get_data(peer.get_available_bytes())[1])
		while bytes.size()>=11:
			var head := bytes.slice(0,6)
			Frames.mask_range(head,0,6,Driver.Wire.MASK)
			var size := head.decode_u32(0)+4
			if bytes.size()<size:
				return
			var packet := bytes.slice(0,size)
			bytes = bytes.slice(size)
			Frames.mask_range(packet,0,size,Driver.Wire.MASK)
			answer(packet.decode_u16(4),packet.slice(11))

	func answer(command:int,body:PackedByteArray):
		match command:
			104:
				var role := body.get_string_from_utf8().get_slice(":",1).to_int()
				put([Frames.frame(104,Codec.encode("role_data",{1:role,2:"An %d"%role,4:3,5:20,12:map,13:70,14:30,16:50,17:50,
					25:20,27:[],45:0,49:points,28:learnt}))])
			105: put([Frames.frame(105,"%s:0"%body.get_string_from_utf8().get_slice(":",0))])
			106:
				var reply := Frames.frame(106,body.get_string_from_utf8())
				if split:
					put(before)
					await Engine.get_main_loop().create_timer(0.05).timeout
					put([reply]+after)
				else:
					put(before+[reply]+after)
			123:
				var asked = Codec.decode("scmap_change",body)
				map = asked[3]
				moves.append(map)
				put([Frames.frame(123,Codec.encode("scmap_change",{1:asked[1],2:1,3:map,4:900,5:200,7:-1}))]+trailing)

var server := Server.new()
var driver := Driver.new()
var panel := preload("res://src/ui/skill_tree.gd").new()
var failures := 0

func _init():
	verify.call_deferred()

func check(good:bool,what:String):
	if not good:
		failures += 1
		print("FAIL ",what)

func wait(done:Callable,what:String):
	var end := Time.get_ticks_msec()+3000
	while not done.call():
		if Time.get_ticks_msec()>=end:
			check(false,what)
			return
		await process_frame

func login(role:int,again:=false):
	driver.socket = driver.new_link()
	driver.parser = Driver.Wire.new()
	assert(driver.socket.open(server.link.get_local_port(),Time.get_ticks_msec()))
	await wait(func(): return driver.socket.poll(Time.get_ticks_msec()) and driver.socket.state==driver.Link.State.OPEN,"mở kết nối")
	driver.role_id = role
	check(await driver.enter(again) and await driver.begin_play(),"vào game")

func travel(map:int):
	assert(driver.portal({"map":map,"key":1,"x":900,"y":200}))
	await wait(func(): return driver.transfer,"đổi bản đồ")
	driver.transfer = false

func items() -> Array:
	return driver.character[27].map(func(row): return row[1]) if driver.character[27] else []

# Mở bảng từ dữ liệu phiên, chọn từng thẻ nhánh rồi xem nút trên từng ô.
func skill_panel(points:int,what:String):
	var role:Dictionary = driver.character
	var book := {}
	for id in LEARNT:
		book[str(id)] = {"ID":id,"Name":"Kỹ năng %d"%id,"RequireLevel":10,"MaxSkillLevel":20,"Icon":"a","ShortDesc":""}
	var tree := SkillTree.new()
	tree.load_rows(FACTION,role[45],role[5],role[49],role[28],book,1)
	var shown := 0
	for tab in [1,2]:
		tree.choose(tab)
		panel.selected = -1
		panel.display(tree.view())
		shown += panel.cells.filter(func(cell): return cell.more.visible and not cell.more.disabled and cell.less.visible).size()
	check(shown==4,what+": có nút cộng, trừ điểm ở %d/4 chiêu"%shown)
	check(panel.points.text==str(points),what+": còn %s điểm, cần %d"%[panel.points.text,points])
	check(role[28].all(func(row): return row[6]==2),what+": đủ cấp cộng thêm")
	tree.adjust(0,1)
	check(tree.order().get("changes",{})=={59:1},what+": cộng được một điểm")

func verify():
	server.learnt = rows(false)
	process_frame.connect(server.tick)
	assert(server.link.listen(0,"127.0.0.1")==OK)
	root.add_child(driver)
	root.add_child(panel)

	# Đăng nhập: gói đến cùng lượt đọc với trả lời 106, rồi đến trước một nhịp.
	for apart in [false,true]:
		server.split = apart
		server.before = [skills(14)]
		await login(9)
		skill_panel(14,"đăng nhập, %s"%("đến trước một nhịp" if apart else "đến cùng lượt đọc"))
		if not apart:
			driver.drop()

	# Nối lại sau khi rớt mạng, nhân vật cũ còn giữ trên màn hình.
	driver.interrupted()
	server.before = [skills(15)]
	await login(9,true)
	skill_panel(15,"nối lại")

	# Đúng thứ tự: gói mới thắng gói cũ, gói sau trả lời 106 thắng mọi gói trước nó.
	server.split = false
	driver.drop()
	server.before = [skills(16),health(9,30),skills(17),health(9,20)]
	await login(9)
	skill_panel(17,"hai danh sách liên tiếp")
	check(driver.character[16]==20,"máu theo gói cuối, đang là %d"%driver.character[16])
	driver.drop()
	server.after = [skills(18),health(9,10)]
	await login(9)
	skill_panel(18,"danh sách sau trả lời 106")
	check(driver.character[16]==10,"máu theo gói sau trả lời 106, đang là %d"%driver.character[16])
	server.after = []

	# Đổi bản đồ: gói dính liền sau trả lời 123 và gói đến trong lúc tải bản đồ.
	server.before = [skills(19),health(9,35)]
	server.trailing = [chat("liền sau 123"),goods(9,101)]
	driver.chat.clear()
	driver.take_bag()
	driver.item_hints.clear()
	await travel(55)
	server.put([chat("đang tải"),goods(9,102),Frames.frame(50002,"Thông báo khi đang tải")])
	for i in 10:
		await process_frame
	check(await driver.begin_play(),"vào bản đồ mới")
	skill_panel(19,"đổi bản đồ")
	check(driver.character[16]==35,"máu khi đang tải, đang là %d"%driver.character[16])
	check(driver.chat.map(func(row): return row[3])==["liền sau 123","đang tải"],"tin chat khi đang tải: %d/2"%driver.chat.size())
	check(driver.tips==["Thông báo khi đang tải"],"thông báo khi đang tải")
	check(items()==[101,102],"đồ nhận khi đang tải: %d/2"%items().size())
	check(driver.item_hints.size()==2 and driver.take_bag().size()==2,"báo nhận đồ khi đang tải")
	server.trailing = []

	# Máy chủ dời nhân vật đi ngay trong lúc tải: client phải xin sang bản đồ đó.
	server.before = [Frames.frame(162,"9:77:900:200:0:0")]
	await travel(56)
	server.moves.clear()
	check(await driver.begin_play(),"vào bản đồ khi bị dời")
	await wait(func(): return driver.transfer,"sang bản đồ máy chủ dời tới")
	check(server.moves==[77] and driver.map_id==77,"đang ở bản đồ %d, cần 77"%driver.map_id)
	driver.transfer = false
	server.before = []
	check(await driver.begin_play(),"vào bản đồ được dời tới")

	# Rớt mạng khi đang tải rồi đổi nhân vật: không gói nào của nhân vật 9 được áp dụng cho nhân vật 10.
	server.trailing = [skills(77),chat("của nhân vật 9"),goods(9,103)]
	await travel(57)
	driver.drop()
	driver.chat.clear()
	server.trailing = []
	server.points = 3
	await login(10)
	check(driver.role_name=="An 10" and driver.character[49]==3 and driver.character[28].all(func(row): return not row[7]),"dữ liệu của nhân vật 9 lọt sang")
	check(items().is_empty() and driver.chat.is_empty(),"đồ và chat của nhân vật 9 lọt sang")
	driver.drop()
	server.before = [skills(3)]
	await login(10)
	skill_panel(3,"đổi nhân vật")

	# Chỉ lượt chờ 106 mới giữ gói.
	driver.active = false
	driver.ingest(skills(99),105)
	check(driver.character[49]==3 and driver.ingest(Frames.frame(106,"10"),106)!=null and driver.character[49]==3,"không giữ gói khi chờ 105")
	process_frame.disconnect(server.tick)
	driver.drop()
	driver.free()
	panel.free()
	print("FAILED %d"%failures if failures else "PASS early frames on login, reconnect, role switch and map change")
	quit(mini(failures,1))
