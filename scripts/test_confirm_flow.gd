extends "test_client_app.gd"

# Mọi luồng hỏi lại rồi mới gửi, bấm bằng nút thật trên client mới và client trước đợt 3b: nút trên bảng, hàng đợi của ui,
# game, hộp hỏi, nút Đồng ý hoặc Hủy, lệnh, gói tin. Mỗi luồng ghi rõ lệnh phải gửi, và hai client phải gửi cùng gói tin.
#
# Dữ liệu dựng tay ở tiny(), nên bài này chạy trong CI, không cần out/http/v2.
# KTM_FLOWS=<nhóm,nhóm> chỉ chạy vài nhóm.

const Layouts = preload("res://src/infra/network/layouts.gd")

func tiny() -> Dictionary:
	var skills := {}
	for id in [1,2,3,4,21,69,70,71,59,60,61]:
		skills[str(id)] = {"ID":id,"Name":"Kỹ năng %d"%id,"RequireLevel":10,"MaxSkillLevel":20,"Icon":"atlas","ShortDesc":"Chi tiết",
			"FullDesc":"Mô tả","RawPropertiesConfig":"none","TargetType":"enemy","AttackRadius":96,"Type":1,"WeaponLimit":0,
			"FactionID":0,"SubID":0,"SkillCostType":1}
	var item := {"Name":"Vật phẩm","Category":0,"Genre":17,"DetailType":1,"ParticularType":1,"Level":1,"SuiteID":0,"BindType":0,"Series":0,
		"Price":1,"ItemValue":0,"MakeCost":-1,"ResMale":0,"ResFemale":0,"IsArtifact":false,"IsEquip":false,"IsMedicine":true,
		"IsScriptItem":false,"Icon":"mau","View":"mau","IconBundleDir":"Icon/a.unity3d","IconAtlasName":"a","Intro":""}
	var items := {}
	for id in [ITEM,746,183,21]:
		items[str(id)] = item.merged({"ItemID":id},true)
	items[str(SWORD)] = item.merged({"ItemID":SWORD,"Name":"Đao","Category":13,"Genre":1,"BindType":2,"IsEquip":true,"IsMedicine":false},true)
	var maps := {}
	for id in [35,NEXT_MAP]:
		maps[str(id)] = {"ID":id,"Name":"Bản đồ %d"%id,"Width":3200,"Height":3200,"PartWidth":2048,"PartHeight":2048,"HorizontalCount":2,
			"VerticalCount":2,"MapType":"fight","ShowMiniMap":true}
	var rules := {"IsCopyScene":false,"FreePK":false,"AllowPK":true,"AllowStall":true,"AllowTrade":true,"SubPKValueTick":-1,"AllowChangePKStatus":true}
	var values := {"Magic_Combine_Def":{"MagicSourceDef":[],"MagicDescDef":[]}}
	for name in ["List_Equip_Type_Rate","List_Enhance_Value","List_Strengthen_Value","List_Equip_StarLevel","List_Equip_Random_Pos",
			"List_Equip_Level","List_StarLevelStruct"]:
		values[name] = []
	var schools := {"0":{"Name":"Tân thủ","Elemental":0,"Subs":{}},"3":{"Name":"Đường Môn","Elemental":2,"Subs":{
		"1":{"ID":1,"Name":"Hãm Tĩnh","SkillIDs":[69,70,71]},"2":{"ID":2,"Name":"Tụ Tiễn","SkillIDs":[59,60,61]}}}}
	var kinds := {}
	for name in ["Metal","Wood","Water","Fire","Earth"]:
		kinds[name] = {"Name":name,"SmallImage":"a","NormalImage":"b","BigImage":"c"}
	var levels := {}
	for level in 17:
		levels[str(level)] = {"BodyGlowThreshold":0,"BodyGlowColorFrom":"000000","BodyGlowColorTo":"000000","BodyAlpha":0,"StarColor":"000000","StarAlpha":0}
	var clips := {}
	var textures := {}
	var sheet := ImageTexture.create_from_image(Image.create_empty(8,8,false,Image.FORMAT_RGBA8))
	for name in Loader.HUD:
		textures[name] = sheet
	for name in Loader.ACTIONS:
		for key in [name,"Female-"+name]:
			clips[key] = {"count":1,"period":1000,"poses":range(8).map(func(_i): return [[0,0,8,8,0,0]])}
			textures[key] = sheet
	# Huyền Tinh cấp 1 và cấp 2, loại thường và loại khóa, để ghép.
	for i in 4:
		items[str(183+i)] = item.merged({"ItemID":183+i,"Genre":18,"Level":1+i%2,"BindType":floori(i/2.0),"ItemValue":[100,1000][i%2]},true)
	return {"spells":{"cast":{},"skills":skills,"curves":{},"auto":{},"enchant":{}},"effects":{"buffs":{},"icons":{}},
		"symbols":{"ids":{},"names":{}},"items":items,"upgrades":{"levels":{},"recipes":[],"values":values,"modifiers":[]},"icons":{},"drop_pivots":{},
		"journal":{"tasks":{},"schedule":{},"names":{}},"travel":{"groups":{},"sets":[],"items":{},"common":[]},"textures":textures,"clips":clips,
		"codes":{},"intro":{},"tables":{"maps":maps,"rules":{"35":rules,str(NEXT_MAP):rules},"atlas":{},"colonies":{},"cross":{},"titles":{},
		"offices":[],"mantles":[],"ranks":{},"trades":{},"reputation":[]},
		"visuals":{"elements":kinds,"factions":schools,"portraits":{},"effects":{},"prayers":[],"circle":{},"monsters":{},"clips":[],
			"actions":{},"cues":{"male":{},"female":{},"actors":{},"effects":{}},"glow":{"-1":{"EffectsBySeries":{"0":{"EffectsByLevel":levels}}}},"round_guide":"","parts":{}}}

var marks := []

# Bấm một nút ở cả hai bên bằng chuột, vào giữa nút của từng bên (hai màn chính xếp khác nhau, KiemTheMobile#409).
func push(name:String,find:Callable):
	var points := []
	for side in 2:
		var button = find.call(views[side])
		if not showing(button) or button is BaseButton and button.disabled:
			fail("không bấm được nút %s ở bản %s"%[name,NAMES[side]])
			return
		points.append(button.get_global_transform_with_canvas()*(button.size/2))
	click(points)
	await run(4)

func mark():
	marks = feeds.map(func(feed): return [feed.log.get("lệnh",[]).size(),feed.connection.driver.sent.size()])

func news(side:int) -> Dictionary:
	var feed = feeds[side]
	return {"orders":feed.log.get("lệnh",[]).slice(marks[side][0]),"packets":feed.connection.driver.sent.slice(marks[side][1])}

func learn(points:int):
	var bytes := Proto.encode("role_data",role(35).merged({4:3,45:0,49:points,28:[69,70,71,59,60,61].map(func(id): return {1:id,2:id,3:0,4:0,5:0,6:0,7:true})},true))
	both(func(feed,_view):
		for key in [4,45,49,28]:
			feed.connection.driver.character[key] = Proto.decode("role_data",bytes)[key])
	await run(2)

# hide_all bỏ qua các bảng không có tên trong Surface.
func tidy():
	both(func(_feed,view): view.family.dismiss(); view.team.panel.hide(); view.guild.panel.hide())
	await run(2)
	await hide_all()

# Một hộp xác nhận, chạy hai lần: lần đầu bấm nút từ chối thì không gửi lệnh nào ngoài refused, lần sau bấm đồng ý thì
# gửi đúng wanted. Hai bên cùng gửi như nhau, và lệnh ra tới gói tin nếu bản cũ ra tới gói tin.
func confirm(name:String,prepare:Callable,find:Callable,yes:Callable,no:Callable,wanted:Array,refused:=[]):
	for accepted in [false,true]:
		label = name+(", đồng ý" if accepted else ", từ chối")
		await tidy()
		await prepare.call()
		await ready()
		mark()
		if find.is_valid():
			await push("mở hộp",find)
		for side in 2:
			check(showing(yes.call(views[side])),"hộp không hiện ở bản "+NAMES[side])
			check(news(side).orders.is_empty(),"chưa trả lời mà bản %s đã gửi: %s"%[NAMES[side],news(side).orders])
		await push("đồng ý" if accepted else "từ chối",yes if accepted else no)
		await run(3)
		result(wanted if accepted else refused)
		for side in 2:
			check(not showing(yes.call(views[side])),"hộp không đóng ở bản "+NAMES[side])

# Một nút gửi thẳng, không hỏi lại.
func direct(name:String,find:Callable,wanted:Array):
	label = name
	await ready()
	mark()
	await push(name,find)
	await run(3)
	result(wanted)

# Hỏi server thì có vòng chờ che màn; server thử không trả lời nên bỏ vòng chờ.
func ready():
	both(func(_feed,view): view.query_progress.clear())
	await run()

func result(wanted:Array):
	var got := [news(0),news(1)]
	for side in 2:
		if not matches(got[side].orders,wanted):
			fail("bản %s gửi %s, đáng lẽ %s"%[NAMES[side],got[side].orders,wanted])
	check(str(got[0].orders)==str(got[1].orders),"lệnh: cũ %s, mới %s"%[got[0].orders,got[1].orders])
	check(str(got[0].packets)==str(got[1].packets),"gói tin: cũ %s, mới %s"%[got[0].packets,got[1].packets])
	check(wanted.is_empty() or got[1].packets or label in OFFLINE,"có lệnh mà không có gói tin")
	table.append([label,got[1].orders.map(func(row): return row[0]),got[1].packets.map(func(row): return row[0])])

# wanted ghi các trường quan trọng của từng lệnh.
static func matches(orders:Array,wanted:Array) -> bool:
	if orders.size()!=wanted.size():
		return false
	for i in orders.size():
		if orders[i][0]!=wanted[i][0]:
			return false
		for key in wanted[i][1]:
			if str(orders[i][1].get(key))!=str(wanted[i][1][key]):
				return false
	return true

const NAMES := ["cũ","mới"]
# Lệnh không có gói tin: mở trang nạp thẻ, nối lại mạng, đóng bảng phúc lợi.
const OFFLINE := ["phúc lợi: đóng","hỏi nạp thẻ, đồng ý","mất kết nối: đăng nhập lại"]
var table := []

static func showing(control) -> bool:
	return control!=null and is_instance_valid(control) and control.is_visible_in_tree()

static func captioned(node:Node,caption:String):
	for button in node.find_children("*","Button",true,false):
		if button.text==caption and button.is_visible_in_tree():
			return button
	return null

# Nút thao tác trên thẻ món.
func action(caption:String) -> Callable:
	return func(view): return captioned(view.item_details.actions,caption)

# Ô món của ba bảng cường hóa.
func forge_cell(panel:Control,db:int):
	for button in panel.bag.get_children():
		if button.get_meta("item",{}).get("db")==db and showing(button):
			return button
	return null

func slot_of(node:Node,db:int):
	for button in node.find_children("*","Button",true,false):
		if button.get("entry") is Dictionary and button.entry.get("source",{}).get(1)==db and button.is_visible_in_tree():
			return button
	return null

func open_tree():
	await learn(5)
	await push("Kỹ Năng",func(view): return view.skill_tree.launch)
	await push("nhánh",func(view): return view.skill_tree.tabs.get_child(1))
	await push("cộng điểm",func(view): return view.skill_tree.cells[0].more)

func check_skill():
	var yes := func(view): return view.skill_tree.prompt.dialog.accept
	var no := func(view): return view.skill_tree.prompt.dialog.cancel
	await confirm("kỹ năng: chọn nhánh",open_tree,func(view): return view.skill_tree.apply,yes,no,[["distribute",{"route":1,"changes":{69:1}}]])
	await confirm("kỹ năng: đổi nhánh khi còn điểm",open_tree,func(view): return view.skill_tree.tabs.get_child(2),yes,no,[])
	check(views.all(func(view): return view.skill_tree.selected==2),"đồng ý thì sang nhánh kia: %s"%[views.map(func(view): return view.skill_tree.selected)])
	await confirm("kỹ năng: đóng khi còn điểm",open_tree,func(view): return view.skill_tree.close,yes,no,[])
	check(views.all(func(view): return not view.skill_tree.panel.visible),"đồng ý thì đóng bảng kỹ năng")

func open_card(db:int):
	await push("Túi đồ",func(view): return view.bottom.bag)
	await push("món",func(view): return slot_of(view.bag,db))

func check_bag():
	var yes := func(view): return view.bag.prompt.popup.dialog.accept
	var no := func(view): return view.bag.prompt.popup.dialog.cancel
	await confirm("túi: vứt bỏ",open_card.bind(801),action("Vứt bỏ"),yes,no,[["bag_modify",{"action":"discard","confirmed":true}]])
	await confirm("túi: tách",open_card.bind(801),action("Tách"),yes,no,[["bag_modify",{"action":"split","amount":1}]])
	await confirm("túi: mặc món chưa khóa",open_card.bind(820),action("Trang bị"),yes,no,[["bag_modify",{"action":"equip","confirmed":true}]])
	await hide_all()
	await open_card(801)
	await direct("túi: sử dụng",action("Sử dụng"),[["use_items",{"ids":[801]}]])
	for accepted in [false,true]:
		await hide_all()
		await open_card(801)
		await push("Quảng bá",action("Quảng bá"))
		both(func(_feed,view): view.bag.advertisement.content.text = "bán rẻ")
		await direct("túi: quảng bá, "+("đồng ý" if accepted else "từ chối"),func(view): return view.bag.advertisement.ok if accepted else view.bag.advertisement.close,
			[["warehouse",{"action":"advertise","db":801,"content":"bán rẻ"}]] if accepted else [])

func check_profile():
	var yes := func(view): return view.profile.allocation.popup.dialog.accept
	var no := func(view): return view.profile.allocation.popup.dialog.cancel
	var open := func():
		both(func(_feed,view): view.profile.panel.show(); view.profile.allocation.stats = {1:5,13:10,14:10,15:10,16:10}; view.profile.allocation.open())
		await run(2)
		await push("cộng tiềm năng",func(view): return view.profile.allocation.rows[0][2])
	await confirm("tiềm năng: lưu",open,func(view): return view.profile.allocation.accept,yes,no,[["attributes",{"points":[1,0,0,0]}]])
	await confirm("tiềm năng: làm lại",open,func(view): return view.profile.allocation.reset,yes,no,[])
	await confirm("tiềm năng: đóng khi chưa lưu",open,func(view): return captioned(view.profile.allocation,"Đóng"),yes,no,[])
	both(func(_feed,view): view.profile.allocation.hide())

const ASK := {1:0,2:0,3:"Hỏi",4:"Đồng ý không?",5:["1"]}

func check_questions():
	var yes := func(view): return view.message_box.stack.back().accept if view.message_box.stack else null
	var no := func(view): return view.message_box.stack.back().cancel if view.message_box.stack else null
	var rows := [["server hỏi",{1:37},"message_reply"],
		["mời vào bang",{"guild":{"op":"guild","action":"reply","id":5,"group":9,"command":50118}},"guild"],
		["gia tộc xin vào bang",{"guild":{"op":"guild","action":"reply","id":5,"group":9,"command":50116}},"guild"],
		["mời giao dịch",{"trade":{"op":"trade","role":18,"ticket":4}},"trade"],["mời tỷ thí",{"duel":18},"duel"]]
	for row in rows:
		await confirm(row[0],once.bind({"prompt":ASK.merged(row[1],true)}),Callable(),yes,no,[[row[2],{"accepted":true}]],[[row[2],{"accepted":false}]])
	await confirm("hỏi nạp thẻ",once.bind({"prompt":ASK.merged({"top_up":true})}),Callable(),yes,no,[["shop",{"action":"top_up"}]])
	await confirm("tuyên chiến",each_event.bind([{"op":"fight","role":18,"name":"Bình","points":0}]),Callable(),yes,no,[["fight",{"role":18,"confirmed":true}]])

# Bộ mã hóa của client không viết được vài gói chỉ có server gửi, nên bài này tự viết.
static func body_of(layout:String,values:Dictionary) -> PackedByteArray:
	var bytes := PackedByteArray()
	var kinds:PackedStringArray = Layouts.TYPES[layout].split(" ")
	for i in kinds.size():
		var kind:String = kinds[i].trim_prefix("*")
		if not values.has(i+1) or kind.begins_with("%"):
			continue
		for value in (values[i+1] if kinds[i].begins_with("*") else [values[i+1]]):
			if Layouts.TYPES.has(kind):
				Proto.append_value(bytes,i+1,"bytes",body_of(kind,value))
			else:
				Proto.append_value(bytes,i+1,kind,value,true)
	return bytes

# Tin của server, để phiên của từng bên có đủ trạng thái và tự quyết định gói gửi đi.
func serve(code:int,layout:String,data:Dictionary):
	send(Frames.frame(code,Proto.encode(layout,data)))
	await run(2)

func own(fields:Dictionary):
	both(func(feed,_view): feed.connection.driver.character.merge(fields,true))

func check_family():
	var member := func(id:int,name:String,rank:int): return {1:id,2:name,3:1,4:rank,5:50,6:0}
	var open := func(rank:int):
		both(func(feed,_view): feed.connection.driver.family.clear())
		own({8:9,39:rank})
		await serve(50092,"family",{1:9,2:"Tộc",3:1,4:2,5:"Tôn chỉ",6:"Yêu cầu",7:[member.call(ME,"QA",rank),member.call(18,"Bình",0)],
			9:[{1:1,2:77,3:"Xin",4:1,5:20,6:1}],10:100,11:0})
	var pick := func(find:Callable):
		await open.call(1)
		await push("chọn người",find)
	var yes := func(view): return view.family.popup.dialog.accept
	var no := func(view): return view.family.popup.dialog.cancel
	var peer := func(view): return view.family.rows.buttons[1]
	var option := func(caption:String): return func(view): return captioned(view.family.controls,caption)
	await confirm("gia tộc: rời tộc",open.bind(0),option.call("Rời tộc"),yes,no,[["family",{"action":"quit","confirmed":true}],["family",{"action":"close"}]])
	await confirm("gia tộc: trục xuất",pick.bind(peer),option.call("Trục xuất"),yes,no,[["family",{"action":"kick","id":18,"confirmed":true}]])
	var appoint := func():
		await pick.call(peer)
		await push("bổ nhiệm",option.call("Bổ nhiệm"))
	await confirm("gia tộc: bổ nhiệm",appoint,option.call("Tộc phó"),yes,no,[["family",{"action":"appoint","id":18,"rank":2}]])
	var request := func(view): return view.family.info.commands.requests
	await confirm("gia tộc: duyệt đơn",pick.bind(request),option.call("Duyệt"),yes,no,[["family",{"action":"admit","id":77}]])
	await confirm("gia tộc: từ chối đơn",pick.bind(request),option.call("Từ chối"),yes,no,[["family",{"action":"deny","id":77}]])

	own({8:0,39:0})
	var row := PackedByteArray()
	Proto.append_value(row,1,"bytes",body_of("family_info",{1:9,2:"Tộc",3:"Bình",4:5,5:"Yêu cầu",6:10,7:2,8:""}))
	var list := func():
		both(func(feed,_view): feed.connection.driver.family.clear())
		send(Frames.frame(50085,row))
		await run(2)
		await push("chọn gia tộc",func(view): return view.family.rows.buttons[0])
	await confirm("gia tộc: xin vào",list,func(view): return view.family.submit,yes,no,[["family",{"action":"join","id":9,"confirmed":true}]])

func check_guild():
	var info := {1:24,2:"Bang",3:1,4:2,5:0,6:0,7:900,8:65,9:0,10:15,11:"Tôn chỉ",12:"QA"}
	own({6:24,38:1,39:1,7:5000})
	var open := func(): await serve(50101,"guild_infomation",info)
	var yes := func(view): return view.guild.numbers.dialog.accept
	var no := func(view): return view.guild.numbers.dialog.cancel
	var tool := func(key:String): return func(view):
		view.guild.tools.show()
		return captioned(view.guild.tools,view.guild.CAPTIONS[key])
	for row in [["quit",{}],["withdraw",{"value":1}],["profit",{"value":50}]]:
		await confirm("bang: "+row[0],open,tool.call(row[0]),yes,no,[["guild",row[1].merged({"action":row[0],"confirmed":true})]])
	var donate := func():
		await open.call()
		await push("cống hiến",tool.call("donate"))
		await push("nhập số",func(view): return view.guild.donation)
		await push("nhận số",yes)
	await confirm("bang: cống hiến",donate,func(view): return view.guild.send,yes,no,[["guild",{"action":"donate","value":1,"confirmed":true}]])
	var land := [{1:1,2:6,3:"Thôn",4:1,5:1,6:2,7:24,8:0},{1:2,2:7,3:"Trấn",4:1,5:2,6:2,7:24,8:0}]
	var fields := func():
		await open.call()
		both(func(_feed,view): view.guild.child("land"))
		await run(2)
		await serve(50109,"territory_info",{1:2,2:land})
	yes = func(view): return view.guild.land.popup.dialog.accept
	no = func(view): return view.guild.land.popup.dialog.cancel
	await confirm("bang: thành chính",fields,func(view): return view.guild.land.castle,yes,no,[["guild",{"action":"castle","id":6,"confirmed":true}]])
	await confirm("bang: thuế",fields,func(view): return view.guild.land.change,yes,no,[["guild",{"action":"tax","id":6,"tax":1}]])
	var people := {1:[{1:9,2:"Tộc",3:"QA",4:5}],2:[{1:18,2:"Bình",3:1,4:0,5:40,6:1,7:1,8:0,9:"Tộc",10:1,11:1}],3:1,4:1}
	var list := func():
		send(Frames.frame(50102,body_of("guild_member_data",people)))
		await run(2)
	yes = func(view): return view.guild.list.popup.dialog.accept
	no = func(view): return view.guild.list.popup.dialog.cancel
	await confirm("bang: trục xuất gia tộc",list,func(view): return view.guild.list.kick,yes,no,[["guild",{"action":"kick","id":9,"confirmed":true}]])

func check_trade():
	var sheet := {1:4,2:ME,3:18,4:{ME:[good(702,ITEM,0)],18:[]},5:{ME:10,18:50},6:{ME:0,18:0}}
	for step in ["4:%d:18:1"%ME,"4:18:%d:3"%ME]:
		send(Frames.frame(172,step))
	var open := serve.bind(173,"exchange_data",sheet)
	await confirm("giao dịch: đặt bạc",open,func(view): return view.trade.change,func(view): return view.trade.popup.dialog.accept,
		func(view): return view.trade.popup.dialog.cancel,[["trade",{"action":7,"ticket":4}]])
	await open.call()
	await serve(173,"exchange_data",sheet.merged({6:{ME:1,18:1}},true))
	await direct("giao dịch: đổi",func(view): return view.trade.finish,[["trade",{"action":11,"ticket":4}]])
	await open.call()
	await push("món trong túi",func(view): return slot_of(view.trade.inventory,801))
	await direct("giao dịch: đặt món",action("Đặt lên"),[["trade",{"action":5,"ticket":4}]])
	await push("món đã đặt",func(view): return slot_of(view.trade.offer,702))
	await direct("giao dịch: gỡ món",action("Gỡ xuống"),[["trade",{"action":6,"ticket":4}]])
	await direct("giao dịch: khóa",func(view): return view.trade.confirm,[["trade",{"action":9,"ticket":4}]])
	await direct("giao dịch: hủy",func(view): return view.trade.cancel,[["trade",{"action":4,"ticket":4}]])
	await hide_all()
	var tab := {1:0,2:ME,3:"QA",4:"Gian",5:[good(701,ITEM,0)],6:{701:15}}
	var stall := func():
		send(Frames.frame(175,"1:%d:2"%ME))
		await serve(176,"stall_data",tab)
	var yes := func(view): return view.stalls.popup.dialog.accept
	var no := func(view): return view.stalls.popup.dialog.cancel
	await stall.call()
	await confirm("gian hàng: đóng cửa hàng",stall,func(view): return view.stalls.cancel,yes,no,[["stall",{"action":3}]])
	var listed := func():
		await stall.call()
		await push("món đang bán",func(view): return view.stalls.rows.get_child(0).icon)
	await confirm("gian hàng: gỡ món",listed,action("Gỡ xuống"),yes,no,[["stall",{"action":5,"id":701}]])
	await hide_all()
	await stall.call()
	await push("món trong túi",func(view): return view.stalls.inventory.slots[0])
	await push("đặt lên",action("Đặt lên"))
	await push("giá",func(view): return view.stalls.set_price)
	await push("nhận giá",func(view): return view.stalls.price.dialog.accept)
	await direct("gian hàng: đặt món",func(view): return view.stalls.post,[["stall",{"action":4,"id":801,"price":1}]])
	await hide_all()
	await each_event([{"op":"stall","action":7,"id":18}])
	send(Frames.frame(175,"1:%d:7"%ME))
	await serve(176,"stall_data",tab.merged({2:18},true))
	await push("mua",func(view): return view.stalls.rows.get_child(0).buy)
	await direct("gian hàng: mua",func(view): return view.stalls.post,[["stall",{"action":8,"id":701,"vendor":18,"price":15}]])
	await hide_all()

func check_store():
	own({42:50,7:5000})
	var body := PackedByteArray()
	Proto.append_value(body,1,"goods_data",good(703,ITEM,0).merged({7:1},true),true)
	var open := func():
		send(Frames.frame(206,body))
		await run(2)
	var yes := func(view): return view.warehouse.popup.dialog.accept
	var no := func(view): return view.warehouse.popup.dialog.cancel
	await confirm("kho: gửi bạc",open,func(view): return captioned(view.warehouse,"Gửi bạc"),yes,no,[["warehouse",{"action":"money","amount":1}]])
	await confirm("kho: rút bạc",open,func(view): return captioned(view.warehouse,"Rút bạc"),yes,no,[["warehouse",{"action":"money","amount":-1}]])
	await hide_all()
	await open.call()
	await push("món trong kho",func(view): return slot_of(view.warehouse,703))
	await direct("kho: lấy ra",action("Lấy ra"),[["warehouse",{"action":"transfer","db":703,"site":1}]])
	await push("món trong túi",func(view): return slot_of(view.warehouse,801))
	await direct("kho: cất vào",action("Cất vào"),[["warehouse",{"action":"transfer","db":801,"site":0}]])
	for accepted in [false,true]:
		await hide_all()
		await open.call()
		await push("món trong kho",func(view): return slot_of(view.warehouse,703))
		await push("Quảng bá",action("Quảng bá"))
		both(func(_feed,view): view.warehouse.advertisement.content.text = "bán rẻ")
		await direct("kho: quảng bá, "+("đồng ý" if accepted else "từ chối"),func(view): return view.warehouse.advertisement.ok if accepted else view.warehouse.advertisement.close,
			[["warehouse",{"action":"advertise","db":703,"site":1,"content":"bán rẻ"}]] if accepted else [])
	await hide_all()
	var listing := func(id,price): return {1:id,2:ITEM,3:-1,4:0,5:0,6:0,7:0,8:0,9:0,10:0,11:0,12:price,13:-1,14:-1}
	var tab := {1:"Tạp hóa",2:7,3:[listing.call(1,20),listing.call(2,30)],4:0,5:0,6:"",7:"",8:[]}
	for accepted in [false,true]:
		await hide_all()
		await serve(50032,"shop_tab",tab)
		both(func(_feed,view): view.shop.select(1))
		await run(2)
		await direct("cửa hàng: mua, "+("đồng ý" if accepted else "từ chối"),func(view): return view.shop.buy if accepted else view.shop.cancel,
			[["shop",{"action":"buy","id":2,"count":1}]] if accepted else [])
	both(func(_feed,view): view.shop.switch_to(1))
	await run(2)
	await push("món muốn bán",func(view): return slot_of(view.shop.counter,801))
	await direct("cửa hàng: bán",action("Bán"),[["shop",{"action":"sell","id":801}]])
	for accepted in [false,true]:
		await hide_all()
		await serve(50043,"token_shop",{1:[tab],2:[],3:[]})
		both(func(_feed,view): view.tokens.select(0))
		await run(2)
		await direct("Kỳ Trân Các: mua, "+("đồng ý" if accepted else "từ chối"),func(view): return view.tokens.purchase if accepted else captioned(view.tokens.order,"Hủy"),
			[["shop",{"action":"purchase","id":1,"count":1}]] if accepted else [])
	await hide_all()

func check_other():
	var letter := {1:5,2:0,3:"Hệ thống",4:"Quà",5:0,6:"",7:"Nội dung",8:0,9:0,10:1,11:"",12:"",13:10,14:20,15:[good(1,ITEM,0)]}
	var row := PackedByteArray()
	Proto.append_value(row,1,"bytes",body_of("mail_data",letter))
	for frame in [Frames.frame(365,row),Frames.frame(366,body_of("mail_data",letter))]:
		send(frame)
		await run(2)
	await direct("thư: nhận hết",func(view): return view.mail.claim,[["mail",{"action":"claim","id":5}]])
	await direct("thư: xóa",func(view): return view.mail.remove,[["mail",{"action":"delete","id":5}]])
	await hide_all()
	# Tắt tự nhận lời mời.
	both(func(feed,_view): feed.connection.driver.preferences.data[1][15] = false)
	for accepted in [false,true]:
		send(Frames.frame(50016,"6:18:Bình"))
		await run(2)
		await direct("mời vào đội, "+("đồng ý" if accepted else "từ chối"),func(view): return view.team.dialog.accept if accepted else view.team.dialog.cancel,
			[["team",{"action":"accept" if accepted else "decline","other":18}]])
	both(func(feed,_view): feed.connection.driver.character[16] = 0)
	await once({"revival":{"message":"Bị thương","allowed":true}})
	for i in 3:
		await direct("hồi sinh %d"%(i+1),func(view): return view.revival.buttons[i],[["revive",{"method":i+1}]])
	both(func(feed,_view): feed.connection.driver.character[16] = 200)
	await once({"revival":{"close":true}})
	await run(5)

# Đã có món khác, hoặc món không khắc ấn được: game từ chối.
func refused(panel:String,db:int):
	await push("món bị từ chối",func(view): return forge_cell(view.get(panel),db))
	for turn in 3:
		both(func(_feed,view): view.notifications.reset())
		await push("đặt lên lần %d"%(turn+1),action("Đặt lên"))
		var said := views.map(func(view): return view.notifications.messages.map(func(entry): return entry.node.text))
		check(said[0]==said[1] and said[1].size()==1,"lần %d: game báo lý do, cũ %s, mới %s"%[turn+1,said[0],said[1]])
		check(views.all(func(view): return view.item_details.visible),"lần %d: thẻ món còn mở"%(turn+1))

# Game không nhận món thì thẻ món vẫn mở, nên cùng một nút được bấm nhiều lần. Lần nào game cũng phải trả lời.
func check_forge():
	for row in [["enhance","UIEnhance",820],["signet","UISignetEnhance",822]]:
		label = "cường hóa: "+row[0]
		await once({"windows":[{"open":true,"name":row[1],"args":[]}]})
		await run(3)
		check(views.all(func(view): return view.get(row[0]).visible),"bảng mở")
		if row[0]=="enhance":
			await push("món",func(view): return forge_cell(view.enhance,820))
			await push("đặt lên",action("Đặt lên"))
			check(views.all(func(view): return view.enhance.target.get_meta("item",{}).get("db")==820),"đặt món lên")
		await refused(row[0],822)
		await hide_item()
		if row[0]=="enhance":
			await push("món đang đặt",func(view): return view.enhance.target)
			await push("tháo xuống",action("Tháo xuống"))
			check(views.all(func(view): return not view.enhance.target.get_meta("item",{})),"tháo món xuống")
		await once({"windows":[{"open":false,"name":row[1],"args":[]}]})
		await hide_all()

func hide_item():
	both(func(_feed,view): view.item_details.hide())
	await run()

func role(map_id:int) -> Dictionary:
	var row := super(map_id)
	row[27].append(good(822,SWORD,6))
	return row

func check_rest():
	await serve(50005,"g2_c_lua_npcdialog",{1:5,2:3,3:"Đi đâu?",4:{7:"Về thành"}})
	await direct("Xa Phu: chọn nơi đến",func(view): return view.dialogue.content.get_child(0),[["answer",{"choice":7}]])
	await tidy()
	var pin := func():
		await once({"prompt":{2:2,4:"Nhập mật khẩu cấp 2",5:[],"pin":true}})
		both(func(_feed,view): view.pin_box.edit.text = "123456")
	await confirm("mật khẩu cấp 2",pin,Callable(),func(view): return view.pin_box.accept,func(view): return view.pin_box.cancel,[["second_password",{"value":"123456"}]])
	var yes := func(view): return view.chat.popup.dialog.accept
	var no := func(view): return view.chat.popup.dialog.cancel
	var chat := func():
		await each_event([{"op":"whisper","name":"Bình"}])
		both(func(_feed,view): view.chat.draft.text = "xin chào")
	await confirm("chat: đóng khi chưa gửi",chat,func(view): return captioned(view.chat.panel,"Đóng"),yes,no,[])
	check(views.all(func(view): return not view.chat.panel.visible),"đồng ý thì đóng chat")
	await confirm("chat: xóa lịch sử",each_event.bind([{"op":"whisper","name":"Bình"}]),func(view): return captioned(view.chat.panel,"Xóa"),yes,no,[])
	var voice := func():
		await each_event([{"op":"whisper","name":"Bình"}])
		both(func(_feed,view): view.chat.voice.panel.show(); view.chat.voice.completed(true))
	await confirm("chat: bỏ bản ghi âm",voice,func(view): return view.chat.voice.close,func(view): return view.chat.voice.prompt.dialog.accept,
		func(view): return view.chat.voice.prompt.dialog.cancel,[])
	check(views.all(func(view): return not view.chat.voice.panel.visible),"đồng ý thì đóng khung ghi âm")
	both(func(_feed,view): view.chat.draft.text = ""; view.chat.panel.hide())
	for accepted in [false,true]:
		send(Frames.frame(146,Proto.encode("role_data_mini",{1:1,2:18,3:"Bình",5:1,7:40})))
		send(Frames.frame(142,PackedByteArray()))
		await run(2)
		both(func(_feed,view): view.friends.select(3))
		await run(2)
		await direct("kết bạn, "+("đồng ý" if accepted else "từ chối"),func(view): return view.friends.pending.accept if accepted else view.friends.pending.reject,
			[["friends",{"action":"add" if accepted else "reject","role":18}]])
		both(func(_feed,view): view.friends.panel.hide())
	for field in [old.game,now.game.field]:
		field.tasks.active = [{1:71,2:100}]
	both(func(_feed,view): view.book.panel.show(); view.book.show_detail({"id":100,"db":71,"range":""}))
	await direct("nhiệm vụ: bỏ",func(view): return view.book.abandon,[["abandon",{"id":100,"db":71}]])
	for field in [old.game,now.game.field]:
		field.tasks.active = []
	await tidy()
	await once({"windows":[{"open":true,"name":"UICrystalStoneSynthesis","args":[]}]})
	await run(3)
	# Đặt hai viên lên, tháo một viên, đặt lại rồi ghép.
	for db in [810,811]:
		await push("viên %d"%db,func(view): return slot_of(view.crystals,db))
		await push("đặt lên",action("Đặt lên"))
	await push("viên đã đặt",func(view): return slot_of(view.crystals,811))
	await push("gỡ xuống",func(view): return view.item_details.actions.get_child(0))
	await push("viên 811",func(view): return slot_of(view.crystals,811))
	await push("đặt lên",action("Đặt lên"))
	await direct("Huyền Tinh: ghép",func(view): return view.crystals.submit,[["forge",{}]])
	var rounds := func():
		await once({"boards":[[50095,{"step":0,"rows":[[ITEM,2]]}]]})
		await once({"boards":[[50095,{"step":2}]]})
	await confirm("Du Long Các: thoát",rounds,func(view): return view.rounds.actions[-1],
		func(view): return view.rounds.confirm.dialog.accept,func(view): return view.rounds.confirm.dialog.cancel,[["rounds",{"action":-1}]])
	both(func(_feed,view): view.rounds.hide())
	var code := func():
		await once({"windows":[{"open":true,"name":"UIGiftCode","args":[]}]})
		await run(3)
		both(func(_feed,view): view.submission.code.text = "ABC")
	await code.call()
	await direct("mã quà: gửi",func(view): return view.submission.send,[["submission",{"code":"ABC"}]])
	await tidy()
	await each_event([{"op":"settings"}])
	await direct("thiết lập: lưu",func(view): return captioned(view.settings,"Lưu"),[["save_settings",{}]])
	await each_event([{"op":"auto_panel"}])
	await direct("tự đánh: lưu",func(view): return captioned(view.auto_panel,"Lưu"),[["save_auto",{}]])
	await tidy()
	# Tải quà hỏng: đồng ý thì tải lại, từ chối thì thôi. Việc tải không phải lệnh gửi server.
	var failed := func():
		await once({"bonus_updates":[null]})
		await once({"bonus_updates":[{1:false,2:[{1:ITEM,2:1}]}]})
		both(func(_feed,view):
			view.resource_bonus.box.show()
			view.resource_bonus.state.next()
			view.resource_bonus.finish(view.resource_bonus.state.token,"network"))
		both(func(feed,_view): feed.log.erase("quà"))
	await confirm("quà tải bản đồ: tải lại",failed,Callable(),func(view): return view.resource_bonus.prompt.dialog.accept,
		func(view): return view.resource_bonus.prompt.dialog.cancel,[])
	var loads := feeds.map(func(feed): return feed.log.get("quà",[]))
	check(str(loads[0])==str(loads[1]) and loads[1].any(func(row): return row[0]=="tải"),"đồng ý thì tải lại: %s"%[loads])
	await once({"bonus_updates":[null]})
	await tidy()

func check_lost():
	for row in [["đăng nhập lại","again","reconnect"],["rời game","leave",""]]:
		await tidy()
		phase("disconnected")
		await run(4)
		await direct("mất kết nối: "+row[0],func(view): return view.offline.get(row[1]),[[row[2],{}]] if row[2] else [])
		phase("playing")
		await run(4)

func check_leave():
	var frame := func(view): return view.client_dialog.frame if view.client_dialog.frame.accept.is_visible_in_tree() else view.client_dialog
	await confirm("thoát game",each_event.bind([{"op":"settings"}]),func(view): return captioned(view.settings,"Thoát\nGame"),
		func(view): return frame.call(view).accept,func(view): return frame.call(view).cancel,[])
	check(old.left==["thoát"] and now.left==["thoát"],"chỉ thoát khi đồng ý: %s"%[[old.left,now.left]])

# Vào cảnh rồi thì không còn gì chờ theo đồng hồ, nên không giữ nhịp khung.
var paced := true

func run(count:=1):
	if paced:
		await super(count)
		return
	for turn in count:
		ticks += 1
		for client in [old,now]:
			seed(ticks)
			client.tick(STEP)
		await process_frame
		observe()

func groups() -> Dictionary:
	return {"ky-nang":check_skill,"tui":check_bag,"nhan-vat":check_profile,"hoi":check_questions,"gia-toc":check_family,"bang":check_guild,
		"mua-ban":check_trade,"kho":check_store,"khac":check_other,"ren":check_forge,"con-lai":check_rest,"thoat":check_leave,"mat-mang":check_lost}

func start():
	root.size = VIEW
	assets = tiny()
	await begin("xác nhận")
	await open_content()
	await enter(35,"trong-game")
	paced = false
	# Túi không có thức ăn nên game nhắc "Không tìm thấy thức ăn!" mỗi 5 giây theo đồng hồ máy, như bản Unity. Tắt tự ăn để
	# câu đó không rơi vào giữa một lần bấm rồi bị đếm là câu trả lời của nút.
	both(func(feed,_view): feed.connection.driver.preferences.data[1][4] = false)
	send(Frames.frame(110,Proto.encode("role_data_mini",{1:1,2:18,3:"Bình",4:0,5:1,6:1,7:40,8:970,9:920,10:2,11:100,12:120,15:-1,16:-1,18:-1,19:-1,20:-1,25:1})))
	both(func(_feed,view): view.bottom.select(true,true))
	await run(5)
	var parts := groups()
	var only := OS.get_environment("KTM_FLOWS")
	for name in parts:
		if not only or name in only.split(","):
			await parts[name].call()
			await tidy()
	for row in table:
		print("LUỒNG %s | lệnh %s | gói %s"%row)
	var logs := feeds.map(func(feed): return feed.log.get("lệnh",[]))
	check(str(logs[0])==str(logs[1]),"cả bài: hai client gửi khác nhau, cũ %d lệnh, mới %d lệnh"%[logs[0].size(),logs[1].size()])
	for text in problems:
		printerr("SCRIPT ERROR: xác nhận: ",text.left(600))
	if problems.is_empty():
		print("PASS %d lượt xác nhận gửi đúng lệnh và cùng gói tin với client trước đợt 3b, %d khung"%[table.size(),ticks])
	quit(1 if problems else 0)
