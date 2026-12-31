extends SceneTree
# Bộ hình Thủy Mặc: tải gói, đọc hình và font, về giao diện cũ khi thiếu, vùng bấm giữ nguyên, chữ đọc được.
# Hình ở đây tự sinh nên chạy được trong CI. Thêm `-- --packs=<thư mục có chung.zip và font.zip>` để kiểm gói thật.
const Kit = preload("res://src/ui/kit.gd")
const Pack = preload("res://src/infra/content/interface_kit.gd")
const Bag = preload("res://src/ui/bag.gd")
const Box = preload("res://src/ui/message_box.gd")
const Talk = preload("res://src/ui/conversation.gd")
const Details = preload("res://src/ui/item_details.gd")
const Dialog = preload("res://src/ui/dialog_frame.gd")
const Offline = preload("res://src/ui/disconnected.gd")
const Revival = preload("res://src/ui/revival.gd")
const Notices = preload("res://src/ui/notifications.gd")
const Hint = preload("res://src/ui/reward_hint.gd")
const HudDress = preload("res://src/ui/hud_dress.gd")
const Guide = preload("res://src/ui/decoration_text.gd")
const EntryDress = preload("res://src/ui/entry_dress.gd")
const Cover = preload("res://src/ui/loading.gd")
const Strip = preload("res://src/ui/effect_strip.gd")
const Role = preload("res://src/ui/role_window.gd")
const Points = preload("res://src/ui/allocation_window.gd")
const Picker = preload("res://src/ui/portrait_picker.gd")
const Tree_ = preload("res://src/ui/skill_tree.gd")
const Hotkeys = preload("res://src/ui/hotkeys.gd")
const Crafting = preload("res://src/ui/crafting.gd")
const Crystals = preload("res://src/ui/crystals.gd")
const Signet = preload("res://src/ui/signet.gd")
const Warehouse = preload("res://src/ui/warehouse.gd")
const Trade = preload("res://src/ui/trade.gd")
const Stalls = preload("res://src/ui/stalls.gd")
const Shop = preload("res://src/ui/shop.gd")
const LevelUp = preload("res://src/ui/equip_level_up.gd")
const Settings = preload("res://src/ui/settings.gd")
const Auto = preload("res://src/ui/auto_panel.gd")
const Choice = preload("res://src/ui/select_item.gd")
const Tokens = preload("res://src/ui/tokens.gd")
const TokenFrame = preload("res://src/ui/token_window.gd")
const Agenda = preload("res://src/ui/agenda.gd")
const Draw = preload("res://src/ui/prize_draw.gd")
const People = preload("res://src/ui/people.gd")
const Standings = preload("res://src/ui/standings.gd")
const Prayer = preload("res://src/ui/prayer.gd")
const MapFrame = preload("res://src/ui/map_window.gd")
const WelfareFrame = preload("res://src/ui/welfare_window.gd")
const Capture = preload("window_capture.gd")
const MapPlan = preload("test_map_window.gd")
const Fixture = preload("prefab_fixture.gd")
const Store_ = preload("res://src/game/shop.gd")
const VIETNAMESE := "aăâbcdđeêghiklmnoôơpqrstuưvxyàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ0123456789.,:;!?%()[]+-/"
const RolePlan = preload("test_role_window.gd")
const PointsPlan = preload("test_allocation_window.gd")
const TokenPlan = preload("test_token_window.gd")
const MARKET := {"thương khố":Warehouse.ART,"giao dịch":Trade.ART,"bày bán":Stalls.ART,"đặt giá":Stalls.ART,"tiệm mua":Shop.ART,"hộp mua":Shop.ART,
	"tiệm bán":Shop.ART,"luyện hóa":LevelUp.ART,"thiết lập":Settings.ART,"tự đánh":Auto.ART,"ô nhanh":Choice.ART,"kỳ trân các":TokenFrame.ART,
	"gói nạp":TokenFrame.ART,"hộp mua đồng":TokenFrame.ART+Tokens.ART}
const EVENTS := {"hoạt động":Agenda.ART,"quay sò":Draw.ART,"xếp hạng":People.ART,"tìm người":People.ART,"người chơi":People.ART,"vị trí":People.ART,
	"xếp hạng sự kiện":Standings.ART,"chúc phúc":Prayer.ART,"bản đồ":MapFrame.ART,"thế giới":MapFrame.ART,"lãnh thổ":MapFrame.ART}
const Rounds = preload("res://src/ui/rounds.gd")
const Submission = preload("res://src/ui/submission.gd")
const Bonus = preload("res://src/ui/resource_bonus.gd")
const Challenge = preload("res://src/ui/challenge.gd")
const Shells = preload("res://src/ui/shells.gd")
const Admin = preload("res://src/ui/admin_sheet.gd")
const Query = preload("res://src/ui/query_progress.gd")
const RARE := {"vỏ sò":Shells.ART,"du long các":Rounds.ART,"nộp vật phẩm":Submission.ART,"giftcode":Submission.ART,"quà tải":Bonus.ART,
	"kiểm tra bot":Challenge.ART,"lệnh gm":Admin.ART}
const Team = preload("res://src/ui/team.gd")
const Nearby = preload("res://src/ui/nearby.gd")
const Inspection = preload("res://src/ui/inspection.gd")
const Advert = preload("res://src/ui/advertise_item.gd")
const Family = preload("res://src/ui/family.gd")
const Guild = preload("res://src/ui/guild.gd")
const ChatPlan = preload("test_chat_window.gd")
const MailPlan = preload("test_mail_window.gd")
const FriendPlan = preload("test_friends_window.gd")
const QuestPlan = preload("test_quest_window.gd")
var base := OS.get_temp_dir()+"/ktm-interface-kit-%d"%OS.get_process_id()
var failures := 0

class Store:
	var folder:String
	func path(item:Dictionary) -> String:
		return folder+"/"+item.name+".zip"

class Transfer extends "res://src/infra/content/updater.gd":
	var index = {}
	var broken := ""
	var asked := []
	var held := false
	var slow := ""

	func fetch(url:String,_limit:int,_destination:="",_progress:Dictionary={}) -> Array:
		asked.append(url)
		while held:
			await get_tree().process_frame
		return [index.to_utf8_buffer()] if index is String else ([JSON.stringify(index).to_utf8_buffer()] if index else [])

	func ensure(item:Dictionary,_progress:Dictionary={}) -> bool:
		asked.append(item.name)
		while item.name==slow:
			await get_tree().process_frame
		return item.name!=broken

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func names(group:="chung") -> Array:
	var result := {}
	for key in Bag.ART+Box.ART+Talk.ART+Details.ART+Dialog.ART+Offline.ART+Revival.ART+Notices.ART:
		if key.get_slice("/",0)==group:
			result[key.get_slice("/",1)] = true
	return result.keys()

func pack(name:String,files:Dictionary) -> String:
	var path := base+"/"+name+".zip"
	DirAccess.remove_absolute(path)                          # bộ trước còn đang mở gói cũ
	var zip := ZIPPacker.new()
	zip.open(path)
	for file in files:
		zip.start_file(file)
		zip.write_file(files[file])
		zip.close_file()
	zip.close()
	return path

func art(missing:="",corrupt:="",schema:=Pack.SCHEMA,group:="chung") -> Dictionary:
	var picture := Image.create_empty(64,48,false,Image.FORMAT_RGBA8)
	picture.fill(Color("557766"))
	var bytes := picture.save_webp_to_buffer()
	var files := {}
	var sizes := {}
	for name in names(group):
		sizes[name] = {"rong":64,"cao":48,"lat":[16,16,16,16]}
		if name!=missing:
			files[name+".webp"] = "hỏng".to_utf8_buffer() if name==corrupt else bytes
	files["ui.json"] = JSON.stringify({"schema":schema,"mon":sizes}).to_utf8_buffer()
	return files

func letters() -> Dictionary:
	var bytes:PackedByteArray = ThemeDB.fallback_font.data
	return {"ChiTangBong-Title.ttf":bytes,"ChiTangBong-Text.ttf":bytes}

func row(name:String) -> Dictionary:
	return {"name":name,"url":"regions/"+name.sha256_text()+".zip","size":512,"sha256":name.sha256_text()}

func index() -> Dictionary:
	return {"schema":1,"packs":(["chung"]+Pack.EXTRAS).reduce(func(all,name): return all.merged({name:row(name)}),{}),"font":row("font")}

func check_index():
	check(Pack.wanted(index()).keys()==["font","chung"],"chỉ lấy font và nhóm đang dùng")
	for bad in [null,[],{},{"schema":2,"packs":index().packs,"font":row("font")},{"schema":1,"packs":[],"font":row("font")},
			{"schema":1,"packs":{},"font":row("font")},{"schema":1,"packs":index().packs},{"schema":"1","packs":3}]:
		check(Pack.wanted(bad)=={},"chỉ mục sai phải bị bỏ: %s"%[bad])
	check(Pack.extras(index()).keys()==Pack.EXTRAS and Pack.extras({"packs":{"ky-nang":"hỏng"}})=={},"nhóm thêm")
	var outside := index()
	outside.packs.chung.url = "https://fixture.invalid/ui.zip"
	check(Pack.wanted(outside)=={},"gói trỏ ra ngoài nguồn phải bị bỏ")

func check_download():
	var update := Transfer.new()
	update.store = Store.new()
	update.store.folder = base
	update.settings = {"origin":"http://fixture.invalid/"}
	root.add_child(update)
	update.index = index()
	var job := {}
	await update.fetch_kit(job)
	check(update.asked==["http://fixture.invalid/regions/ui.json","font","chung"]+Pack.EXTRAS,"tải gói cần trước, nhóm thêm sau: %s"%[update.asked])
	check((await update.take_kit(job,0)).keys()==["font","chung"]+Pack.EXTRAS,"đọc được đủ gói")
	for broken in Pack.EXTRAS:
		update.broken = broken
		job = {}
		await update.fetch_kit(job)
		var groups:Array = (await update.take_kit(job,0)).keys()
		check(groups.size()==1+Pack.EXTRAS.size() and not groups.has(broken),"thiếu %s thì các gói khác vẫn dùng"%broken)
	# Nhóm thêm còn đang tải thì vào game ngay, không chờ hết hạn.
	update.broken = ""
	update.slow = "chan-dung"
	job = {}
	update.fetch_kit(job)
	var start := Time.get_ticks_msec()
	check((await update.take_kit(job,5000)).keys()==["font","chung"] and Time.get_ticks_msec()-start<1000,"nhóm thêm giữ người chơi lại")
	update.slow = ""
	while job.extras.size()<Pack.EXTRAS.size():
		await process_frame
	for broken in ["font","chung"]:
		update.broken = broken
		job = {}
		await update.fetch_kit(job)
		check(await update.take_kit(job,0)=={},"tải hỏng %s thì không dùng bộ hình"%broken)
	update.broken = ""
	for bad in [{},"<html>404</html>","[1]"]:
		update.index = bad
		job = {}
		await update.fetch_kit(job)
		check(await update.take_kit(job,1000)=={},"nguồn không có ui.json")
	update.index = index()
	update.held = true
	job = {}
	update.fetch_kit(job)
	var began := Time.get_ticks_msec()
	check(await update.take_kit(job,200)=={} and Time.get_ticks_msec()-began<1000,"nguồn chậm thì hết hạn là vào game")
	update.held = false
	while not job.has("packs"):
		await process_frame
	check(job.packs.size()==2,"tải tiếp sau khi hết hạn để lần sau dùng")
	update.free()

func read(files:Dictionary,with_font:=true) -> Dictionary:
	return Pack.read({"font":pack("font",letters() if with_font else {}),"chung":pack("chung",files)})

func full() -> Dictionary:
	return read(art()).merged(Pack.read({"hoat-dong":pack("hoat-dong",art("","",Pack.SCHEMA,"hoat-dong"))}))

func window(kit:Dictionary) -> CanvasLayer:
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.open({},{},kit)
	ui.startup.hide()
	ui.cover.hide()
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Sample"})
	ui.hud.hide()
	return ui

func goods() -> Dictionary:
	var slots := {}
	for i in 21:
		slots[i] = {"id":i+1,"count":i+1,"name":"Món","icon":[],"color":Color.WHITE,"source":{1:i+1,11:i},"equip":i>0,"units":i,"tier":0,"strong":50 if i else -1}
	return {"capacity":60,"used":21,"slots":slots}

# Vùng chạm của mọi nút, ô nhập và vùng cuộn, theo thứ tự trong cây.
func areas(node:Control) -> Array:
	return node.find_children("*","Control",true,false).filter(func(item):
		return item.is_visible_in_tree() and item.mouse_filter!=Control.MOUSE_FILTER_IGNORE and (item is BaseButton or item is LineEdit or item is ScrollContainer)
		).map(func(item):
			var area:Rect2 = item.get_global_rect()
			return [item.get_class(),area.position.snapped(Vector2.ONE*0.01),area.size.snapped(Vector2.ONE*0.01),item.mouse_filter])

func touchable(node:Control) -> int:
	return node.find_children("*","Control",true,false).filter(func(item): return item.mouse_filter!=Control.MOUSE_FILTER_IGNORE).size()

var prompts := [
	{1:0,2:0,3:"Thông báo",4:"Xác nhận vứt bỏ?",5:["1"]},
	{1:0,2:0,3:"",4:"Một nút, không tiêu đề",5:["0"]},
	{1:0,2:1,3:"Nhập số lượng",4:"Nhập số lượng muốn tách",5:["1","50"]},
	{1:0,2:0,3:"Một tiêu đề rất dài để thử phần thu chữ cho vừa biển tiêu đề",4:"Câu rất dài. ".repeat(40),5:["1"]}]

func check_areas(extent:Vector2i):
	root.size = extent
	var views := [window({}),window(read(art()))]
	check(views[0].bag.kit==null and views[1].bag.kit!=null and views[1].pin_box.kit!=null,"bộ đủ món thì dùng, không có thì thôi")
	var found := []
	for ui in views:
		ui.layout(Vector2(extent))
		ui.open_bag(goods())
	await process_frame
	await process_frame
	for ui in views:
		found.append(areas(ui.bag))
	check(found[0]==found[1] and found[0].size()>60,"vùng bấm Hành Trang đổi ở cỡ %s"%extent)
	check(touchable(views[0].bag)==touchable(views[1].bag),"hình trang trí nhận chạm")
	for prompt in prompts:
		found = []
		for ui in views:
			ui.message_box.present(prompt.duplicate())
		await process_frame
		for ui in views:
			found.append(areas(ui.message_box))
		check(found[0]==found[1] and found[0].size()>0,"vùng bấm hộp hỏi đổi: %s"%prompt[3])
		var box = views[1].message_box.get_child(-1)
		check(box.plate.visible==(box.title.text!=""),"biển tiêu đề chỉ hiện khi có tiêu đề")
		check(box.title.get_minimum_size().x<=box.plate.size.x,"tiêu đề tràn khỏi biển: %s"%prompt[3])
		for ui in views:
			ui.message_box.dismiss()
	for ui in views:
		ui.free()

func check_actions():
	var ui = window(read(art()))
	ui.layout(Vector2(root.size))
	ui.open_bag(goods())
	await process_frame
	await process_frame
	ui.drain()
	var rims:Array = ui.bag.grid.rims
	var expected := [0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,4,4,4,4]
	for i in 21:
		check(ui.bag.grid.get_child(i).get_theme_stylebox("normal")==rims[expected[i]],"viền phẩm chất ô %d"%i)
	check(ui.bag.grid.get_child(40).get_theme_stylebox("disabled")==rims[0],"ô trống dùng viền thường")
	for step in [[ui.bag.sort_button,{"op":"sort_bag"}],[ui.bag.sell,{"op":"stall","action":1}]]:
		var point:Vector2 = step[0].get_global_rect().get_center()
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			root.push_input(event,true)
		check(ui.drain()==[step[1]],"nút %s"%step[0].text)
	# Hộp tạo sau, khi server hỏi chồng nhau, cũng phải theo bộ hình.
	for text in ["Một","Hai"]:
		ui.message_box.present({1:0,2:0,3:"Thông báo",4:text,5:["1"]})
	for box in ui.find_children("*","ColorRect",true,false):
		if box is Box:
			check(box.kit!=null,"còn hộp hỏi kiểu cũ: %s"%box.get_path())
	ui.free()

func check_missing():
	for case in [["thiếu món túi",read(art("nut_dong")),false,true],["hỏng món túi",read(art("","khung")),false,true],
			["thiếu món của cả hai",read(art("nut_chinh")),false,false],["thiếu font",read(art(),false),false,false],
			["sai schema",read(art("","","khac")),false,false],["không có gói",{},false,false]]:
		var ui = window(case[1])
		ui.layout(Vector2(root.size))
		ui.open_bag(goods())
		check((ui.bag.kit!=null)==case[2] and (ui.pin_box.kit!=null)==case[3],case[0])
		if not case[2]:
			check(ui.bag.grid.rims.is_empty() and ui.bag.grid.face==null,case[0]+": bảng cũ lẫn hình mới")
		ui.free()
	var broken := base+"/hong.zip"
	FileAccess.open(broken,FileAccess.WRITE).store_string("không phải zip")
	check(Pack.read({"font":pack("font",letters()),"chung":broken})=={},"gói hỏng")

# Các màn của đợt 3 theo tên.
func screens(ui) -> Dictionary:
	return {"hội thoại":ui.dialogue,"chi tiết":ui.item_details,"hộp hệ thống":ui.client_dialog.frame,"mất kết nối":ui.offline,
		"hồi sinh":ui.revival,"dòng báo":ui.notifications,"vừa nhận":ui.rewards}

func check_screen_art():
	for case in [["đủ món",full(),["hội thoại","chi tiết","hộp hệ thống","mất kết nối","hồi sinh","dòng báo","vừa nhận"]],["thiếu nhóm hoat-dong",read(art()),["hội thoại","chi tiết","hộp hệ thống","dòng báo","vừa nhận"]],
			["thiếu dong_ds",read(art("dong_ds")),["chi tiết","hộp hệ thống","dòng báo","vừa nhận"]],
			["thiếu sao_trong",read(art("sao_trong")),["hội thoại","hộp hệ thống","dòng báo","vừa nhận"]],
			["thiếu khung_hop_thoai",read(art("khung_hop_thoai")),["hội thoại","chi tiết","dòng báo","vừa nhận"]],
			["hỏng toast",read(art("","toast")),["hội thoại","chi tiết","hộp hệ thống","vừa nhận"]],["không có gói",{},[]]]:
		var ui = window(case[1])
		var found := screens(ui)
		check(found.keys().filter(func(key): return found[key].kit!=null)==case[2],"%s: %s"%[case[0],found.keys().filter(func(key): return found[key].kit!=null)])
		ui.free()

var talks := [
	{"id":1,"npc":7,"title":"<color=yellow>Dã Luyện</color>","body":"Chào <color=yellow>bạn</color>","items":[],"choices":{1:"Một",2:"<color=#00ff2a>Hai</color>",3:"Ba. ".repeat(40),4:"Bốn",5:"Năm"},"selectable":false},
	{"id":1,"npc":7,"title":"Một tên phù rất dài để thử phần thu chữ của biển (7 Ngày)","body":"Dòng. ".repeat(300),"items":[],"choices":{},"selectable":false},
	{"id":1,"npc":7,"title":"Lễ Quan","body":"Chọn","choices":{},"selectable":true,"items":range(9).map(func(i):
		return {"index":i,"name":"Món","icon":[],"quantity":2,"bound":false,"source":{1:i,2:i+1}})}]

func check_screen_areas(extent:Vector2i):
	root.size = extent
	var views := [window({}),window(full())]
	var both := func(work:Callable) -> Array:
		for ui in views:
			work.call(ui)
		await process_frame
		await process_frame
		return views
	await both.call(func(ui): ui.layout(Vector2(extent)))
	for talk in talks:
		await both.call(func(ui): ui.dialogue.display(talk.duplicate(true)))
		check(areas(views[0].dialogue)==areas(views[1].dialogue) and areas(views[0].dialogue).size()>0,"vùng bấm hội thoại đổi: "+talk.title)
	check(touchable(views[0].dialogue)==touchable(views[1].dialogue),"hình trang trí hội thoại nhận chạm")
	views[1].dialogue.pick(3)
	views[1].dialogue.confirm()
	check(views[1].drain().any(func(row): return row.get("op")=="answer" and row.item==3),"chọn phần thưởng")
	await both.call(func(ui): ui.dialogue.display({"close":true}))
	var words = load("res://src/flow/client_dialog.gd")
	for data in [words.message("Rời khỏi trò chơi?","Thoát Game",{"op":"exit_game"},{}),words.message("Câu dài. ".repeat(80),"Tiêu đề dài. ".repeat(9),{}),words.waiting("server")]:
		await both.call(func(ui): ui.client_dialog.present(data))
		# Hộp cũ khi chưa có ảnh dùng khung khác, nên so với chỗ khai trong dialog_frame.gd.
		var box = views[1].client_dialog.frame
		var fresh := Dialog.new()
		root.add_child(fresh)
		fresh.layout(Vector2(extent))
		fresh.present(data)
		check(box.visible and not views[1].client_dialog.panel.visible,"hộp hệ thống dùng khung mới")
		check(areas(fresh)==areas(box),"vùng bấm hộp hệ thống đổi: %s %s %s"%[data.title.left(12),areas(fresh),areas(box)])
		check(box.title.get_minimum_size().x<=box.plate.size.x or box.title.clip_text,"tiêu đề tràn khỏi biển: "+data.title)
		fresh.free()
	views[1].client_dialog.present(words.message("Rời khỏi trò chơi?","Thoát Game",{"op":"exit_game"},{}))
	views[1].client_dialog.frame.accept.pressed.emit()
	check(views[1].drain()==[{"op":"exit_game"}],"nút Đồng ý của Thoát Game")
	# Mất mạng: hình đã nằm trong bộ nhớ nên bảng vẫn hiện khi không đọc được gói nữa.
	views[1].offline.kit.groups.clear()
	for phase in ["disconnected","reconnecting",""]:
		await both.call(func(ui): ui.offline.display(phase))
		check(areas(views[0].offline)==areas(views[1].offline),"vùng bấm Mất Kết Nối đổi: "+phase)
		check(views[1].offline.visible==(phase!=""),"Mất Kết Nối hiện sai: "+phase)
	for allowed in [false,true]:
		await both.call(func(ui): ui.revival.update_prompt({"message":"Địa điểm: <color=green>A</color>","allowed":allowed}))
		check(areas(views[0].revival)==areas(views[1].revival) and areas(views[0].revival).size()==3,"vùng bấm hồi sinh đổi: %s %s"%[areas(views[0].revival),areas(views[1].revival)])
		check(views[1].revival.buttons[1].disabled!=allowed,"nút Hồi sinh tại chỗ")
	for ui in views:
		ui.free()

func check_notices():
	var ui = window(full())
	ui.layout(Vector2(root.size))
	var box = ui.notifications
	var limit:float = 700*box.tip_scale
	for text in ["Ngắn","<color=#ffff00>Dài</color> hai dòng ".repeat(12)]:
		box.push(text)
	box.broadcast("Chạy ngang")
	await process_frame
	box._process(0)
	var ends:float = box.TOAST_ENDS*box.board.get_theme_stylebox("panel").ratio
	for entry in box.messages:
		var node:RichTextLabel = entry.node
		check(node.get_content_width()<=limit and box.board.size.x>=node.get_content_width()+ends*2,"chữ đè lên đầu dải: %s"%node.size)
		check(node.size.y>=node.get_content_height() and absf(node.get_global_rect().get_center().x-box.size.x/2)<1,"dòng báo lệch chỗ")
	# Bảng không che tiêu đề cửa sổ, hộp hỏi, khung mục tiêu và nút chức năng.
	ui.settings.show()
	for extent in [Vector2(1280,800),Vector2(1560,720),Vector2(1280,1024)]:
		for target in [null,ui.monster_face,ui.nearby.target,ui.hotkeys,ui.skill_tree.panel,ui.book.panel,ui.tokens.order]:
			if target:
				target.show()
			ui.layers.arrange()
			ui.layout(extent)
			box.reset()
			for text in ["Một","Hai","Ba"]:
				box.push(text+" câu dài nên phải xuống dòng".repeat(3 if target in [ui.monster_face,ui.nearby.target] else 0))
			box.arrange()
			for word in words_of(target if target else ui.settings):
				check(not box.board.get_rect().intersects(word[1]),"bảng thông báo che \"%s\" ở %s"%[word[0],extent])
			if target in [ui.monster_face,ui.nearby.target]:
				check(not box.board.get_rect().intersects(target.title.get_global_rect()) and not box.board.get_rect().intersects(target.bar.get_global_rect()),"che mục tiêu ở %s"%extent)
			if target==ui.hotkeys:
				for row in target.HEADERS:
					check(not box.board.get_rect().intersects(target.frame.get_global_transform()*row[1]),"che %s ở %s"%[row[0],extent])
			if target:
				target.hide()
	ui.settings.hide()
	await check_notice_room(ui)
	ui.layout(Vector2(root.size))
	box.reset()
	box.broadcast("Chạy ngang")
	box._process(0)
	check(box.marquee.texture==null and box.window.size.is_equal_approx(Vector2(1100.1202,100)),"dải chạy ngang: %s %s"%[box.marquee.texture,box.window.size])
	ui.rewards.push({"id":7,"name":"Đá","count":2,"color":Color.GOLD,"icon":[]})
	ui.rewards._process(0.5)
	check(ui.rewards.get_child(0).kit!=null and ui.rewards.get_child(0).get_child(3).text=="SL: 2","dòng vật phẩm vừa nhận")
	# Không có nền nên chữ phải tách khỏi viền của chính nó, cảnh sáng hay tối đều đọc được.
	for tint in preload("res://src/game/rating.gd").COLORS.values()+["ffffff","001eff"]:
		var hint = Hint.new()
		hint.kit = ui.rewards.kit
		hint.present({"name":"Đá","count":2,"color":Color(tint),"icon":[]},{},Vector2(root.size))
		for label in hint.get_children().filter(func(node): return node is Label):
			check(label.get_theme_constant("outline_size")>=8 and label.get_theme_color("font_outline_color")==Kit.EDGE,"món vừa nhận mất viền chữ")
			check(Kit.contrast(label.get_theme_color("font_color"),Kit.EDGE)>=Kit.CONTRAST,"món vừa nhận khó đọc: "+tint)
		hint.free()
	ui.free()

# Chữ đang thấy trong một cửa sổ và chỗ của từng chữ, bỏ phần bị cuộn khuất.
func words_of(node:Control,clip:=Rect2(-1e4,-1e4,3e4,3e4)) -> Array:
	var result := []
	if not node.is_visible_in_tree():
		return result
	var rect := node.get_global_rect()
	var said:String = node.get_parsed_text() if node is RichTextLabel else str(node.get("text")) if "text" in node else ""
	if said and rect.intersection(clip).has_area():
		if node is Label or node is RichTextLabel:                      # khung chữ thường cao hơn chữ
			rect.size.y = minf(rect.size.y,(node.get_content_height() if node is RichTextLabel else node.get_minimum_size().y)*node.get_global_transform().get_scale().y)
		result.append([said,rect.intersection(clip)])
	if node.get("texts") is Array:                                       # phần chia mục tự vẽ của khung chi tiết
		for row in node.texts:
			var place:Rect2 = (node.get_global_transform()*Rect2(row.at,row.line.get_size())).intersection(clip)
			if place.has_area():
				result.append([row.text,place])
	if node.clip_contents or node is ScrollContainer:
		clip = clip.intersection(node.get_global_rect())
	for child in node.get_children():
		if child is Control:
			result.append_array(words_of(child,clip))
	return result

# Hộp Trọng Thương, khung chi tiết và Thiết Lập Kỹ Năng ở 1920x1200, 2340x1080: mọi câu báo đều hiện mà không đè chữ nào của cửa sổ.
func check_notice_room(ui):
	var box = ui.notifications
	var text := "Địa điểm trọng thương: <color=green>Thạch Cổ Trấn</color>.\nTự động về thành sau 30 giây."
	var row := {"name":"Long Vân Kiếm","icon":"món","color":Color.WHITE,"quality":"orange","units":15,"author":"","unmet":false,"price":"Giá bán: 1 Bạc",
		"lines":range(40).map(func(i): return ["Dòng %d"%i,"ffffff"])}
	var opening := {"Trọng Thương":[ui.revival,func(): ui.revival.update_prompt({"message":text,"allowed":true})],
		"chi tiết vật phẩm":[ui.item_details,func(): ui.item_details.display({"main":row,"other":{},"actions":[]},{},ui.hud.textures)],
		"Thiết Lập Kỹ Năng":[ui.hotkeys,func(): ui.hotkeys.open({"slots":[{},{},{},{},{},{}],"groups":[[],[],[]]})]}
	for name in opening:
		var window:Control = opening[name][0]
		for extent in [Vector2(1280,800),Vector2(1560,720)]:
			ui.layout(extent)
			opening[name][1].call()
			for i in 5:                                             # khung chi tiết đo chữ xong mới hiện
				await process_frame
			ui.layers.arrange()
			ui.layout(extent)
			if window==ui.revival:                                  # biển tiêu đề nhô lên khỏi khung cũng phải chừa
				var plate:Rect2 = window.panel.get_global_transform()*window.PLATE
				check(ui.uncovered(extent).any(func(area): return area.grow(1).encloses(plate)),"chưa chừa biển Trọng Thương ở %s"%extent)
			box.reset()
			var lines := ["Vị trí đích không thể đến được!","Không tìm thấy rượu!","Nhận thưởng thành công!"]
			for line in lines+[lines[2]]:
				box.push(line)
			var seen := {}
			var words := words_of(window)
			check(words.size()>2,"%s không có chữ"%name)
			for i in 80:
				ui.layout(extent)
				box._process(0.1)
				check(not box.slim or box.messages.filter(func(entry): return entry.node.visible).size()<=1,"dạng gọn chỉ hiện một câu")
				for entry in box.messages:
					if entry.node.visible and box.board.visible:
						seen[entry.text] = seen.get(entry.text,0)+1
				for word in words:
					check(not box.board.visible or not box.board.get_rect().intersects(word[1]),"%s %s: bảng %s che \"%s\" %s"%[name,extent,box.board.get_rect(),word[0].left(30),word[1]])
				check(not box.board.visible or Rect2(Vector2.ZERO,extent).encloses(box.board.get_rect()),"bảng ra ngoài màn hình")
			check(lines.all(func(line): return seen.get(line,0)>=14),"%s %s: có câu không kịp đọc %s"%[name,extent,seen])
			print("NOTICE_ROOM %s %s %s gọn=%s"%[name,extent,box.board.get_rect(),box.slim])
			window.hide()

# Không mở cửa sổ thì bảng báo ở đỉnh màn hoặc ngay trên khung chat, không đè nhân vật, mục tiêu, nút hay mảnh nào của màn chính
# (KiemTheMobile#409).
func check_notice_spot():
	var before := root.size
	var ride := "Không thể thay đổi trạng thái cưỡi ngựa lúc này, hãy chờ 5 giây rồi thử lại!"
	var texts := {"ngắn":["Vị trí đích không thể đến được!"],"dài":[ride,"Nhận thưởng chúc phúc thành công, danh vọng chúc phúc tăng 1 điểm!","Không tìm thấy rượu!"]}
	for extent in [Vector2i(1280,800),Vector2i(1560,720),Vector2i(1600,720),Vector2i(1280,720)]:
		root.size = extent
		var ui = main_screen(main_art("",preload("res://src/ui/notifications.gd").ART))
		var box = ui.notifications
		check(box.kit!=null,"thiếu hình dải báo")
		for margin in [0.0,42.0]:
			for fold in [false,true]:
				if ui.top_functions.expanded==fold:
					ui.top_functions.slide(not fold)
					ui.top_functions._process(9)
				for scene in ["không","quái","người","chạy ngang","tự đánh","sát mép map"]:
					var view := Vector2(extent)
					var focus := view/2+Vector2(0,44 if scene!="sát mép map" else -200)
					var row := {"id":9,"leader":true,"mounted":true,"point":focus-Vector2(0,105),"hp":50,"mp":50,"hp_color":Color.RED,"color":Color.WHITE,"team":"","pk":"","name":"Độc Cô Cầu Bại","guild":"","title":"",
						"personal":"Thiên Hạ Đệ Nhất Cao Thủ","office_image":null,"mantle_image":null}
					ui.role_headers.rows = [row]
					ui.monster_face.visible = scene=="quái"
					ui.nearby.target.visible = scene=="người"
					ui.caption.display(view,null,false,scene=="tự đánh")
					box.marquee.visible = scene=="chạy ngang"
					var data:Dictionary = SCREEN.duplicate(true)
					data.merge({"margin":margin,"focus":focus,"zoom":1.5,"effects":range(12).map(func(i): return {"icon":TILES.buff,"timer":"1:00","id":i})},true)
					ui.layout(view,margin)
					ui.hud.refresh_effects(data.effects,margin)
					ui.draw_state(data)
					await process_frame
					var taboo := around_edges(ui,margin)
					taboo.merge({"người":Rect2(focus-Vector2(100,105),Vector2(200,120)),"nhãn":Rect2(row.point-Vector2(120,75)*ui.team.launcher.scale.x*1.2,Vector2(240,75)*ui.team.launcher.scale.x*1.2),
						"hiệu ứng":ui.hud.strip.get_global_rect(),"thu gọn nút":ui.top_functions.unfold.get_global_rect() if fold else ui.top_functions.fold.get_global_rect(),
						"bản đồ":ui.radar.get_global_rect()})
					if not fold:
						for i in ui.top_functions.buttons.size():
							taboo["chức năng %d"%i] = ui.top_functions.buttons[i].get_global_rect()
					if scene=="quái":
						taboo["mục tiêu"] = ui.monster_face.get_global_transform()*ui.monster_face.border.get_rect().merge(ui.monster_face.bar.get_rect())
					if scene=="người":
						taboo["mục tiêu"] = ui.nearby.target.get_global_transform()*ui.nearby.target.border.get_rect().merge(ui.nearby.target.bar.get_rect())
					if scene=="chạy ngang":
						taboo["dải"] = box.marquee.get_global_rect()
					for key in ["người","nhãn"]:
						check(ui.own_figure().encloses(taboo[key]),"chỗ của nhân vật thiếu %s ở %s: %s"%[key,extent,ui.own_figure()])
					for kind in texts:
						box.reset()
						box.marquee.visible = scene=="chạy ngang"
						for text in texts[kind]:
							box.push(text)
						ui.layout(view,margin)
						box.arrange()
						var place:Rect2 = box.board.get_rect()
						var told := "%s lề %d thu gọn=%s %s %s %s"%[extent,margin,fold,scene,kind,place]
						if scene=="tự đánh" and kind=="ngắn":
							check(not place.intersects(ui.caption.duel.get_global_rect()) and box.faint.size()==1,"bảng báo đè dòng tự đánh: "+told)
						for key in taboo:
							check(not place.intersects(taboo[key]),"bảng báo đè %s %s: %s"%[key,taboo[key],told])
						check(Rect2(Vector2.ZERO,view).encloses(place),"bảng báo ra ngoài màn: "+told)
						check(place.position.y==box.GAP or is_equal_approx(place.end.y,box.bed.position.y-box.GAP),"bảng báo không ở đỉnh màn hay trên khung chat: "+told)
						if not fold and margin==0:
							print("NOTICE_SPOT ",told," gọn=",box.slim)
		ui.free()
	root.size = before

# Bấm liên tiếp thì câu đếm ngược tới lại, có lúc y nguyên, có lúc khác số. Chữ luôn nằm trong bảng (KiemTheMobile#405).
func check_notice_tick():
	var before := root.size
	var wait := "Không thể thay đổi trạng thái cưỡi ngựa lúc này, hãy chờ %d giây rồi thử lại!"
	for extent in [Vector2i(1280,800),Vector2i(1560,720)]:
		root.size = extent
		for open in [false,true]:
			var ui = main_screen(main_art("",Notices.ART))
			var box = ui.notifications
			ui.revival.visible = open
			if open:
				ui.revival.update_prompt({"message":"Tự động về thành sau 30 giây.","allowed":true})
			ui.layout(Vector2(extent))
			for seconds in [12,12,11,11,10,9,9,9]:
				box.push(wait%seconds)
				for i in 2:
					ui.layout(Vector2(extent))
					box._process(0.05)
					var node:RichTextLabel = box.messages[0].node
					var words := Rect2(node.position+Vector2((node.size.x-node.get_content_width())/2,0),Vector2(node.get_content_width(),node.get_content_height()))
					check(node.get_parsed_text().contains(str(seconds)) and box.messages.size()==1,"câu đếm ngược không đổi số tại chỗ")
					check(Rect2(Vector2.ZERO,box.board.size).grow(1).encloses(words),"%s, còn %d giây, có cửa sổ %s: chữ %s tràn khỏi bảng %s"%[extent,seconds,open,words,box.board.size])
			ui.free()
	root.size = before

# Bảng báo đứng yên thì không đi hết các cửa sổ và không đo lại chữ ở mỗi khung. Mở cửa sổ hay có mục tiêu thì tính lại ngay.
# Phần có nét của một dòng chữ thưởng, kể cả viền, trên màn hình.
func inked(label:Label) -> Rect2:
	var face := label.get_theme_font("font")
	var points := Vector2i(label.get_theme_font_size("font_size"),label.get_theme_constant("outline_size"))
	var line := TextLine.new()
	line.add_string(label.text,face,points.x)
	var pen := Vector2((label.size.x-line.get_line_width())/2,(label.size.y-line.get_size().y)/2+line.get_line_ascent())
	var result := Rect2(pen,Vector2.ZERO)
	var server := TextServerManager.get_primary_interface()
	for glyph in server.shaped_text_get_glyphs(line.get_rid()):
		if glyph.font_rid.is_valid():
			var from:Vector2 = pen+glyph.offset+server.font_get_glyph_offset(glyph.font_rid,points,glyph.index)
			result = result.merge(Rect2(from,server.font_get_glyph_size(glyph.font_rid,points,glyph.index)))
		pen.x += glyph.advance
	return label.get_global_transform()*result

# Chữ thưởng tới liên tục khi Auto Train: không đè dòng "Tự động đánh", "Tự tìm đường", các dòng không đè nhau (KiemTheMobile#422).
func check_gain_rows():
	var before := root.size
	for extent in [Vector2i(1280,800),Vector2i(1560,720),Vector2i(1280,720)]:
		root.size = extent
		var ui = main_screen(main_art())
		var gains = ui.gains
		gains.set_process(false)
		for i in 40:
			gains.enqueue({"text":"Bạc khóa +128" if i%2 else "Kinh nghiệm +1062","money":i%2==1})
		# Dải bật, thêm dải, rồi tắt giữa lúc chữ đang chạy.
		for scene in [[false,false],[false,true],[true,true],[true,false],[false,false]]:
			ui.caption.display(Vector2(extent),null,scene[0],scene[1])
			if "avoid" in gains:
				gains.avoid = ui.caption.shown()
			for step in 12:
				gains._process(0.25)
				var rows:Array = gains.active.map(func(entry): return inked(entry.label))
				for strip in [ui.caption.guide,ui.caption.duel]:
					for area in [strip.get_global_rect(),strip.get_child(0).get_global_rect()]:
						check(not strip.visible or not rows.any(func(row): return row.intersects(area)),"chữ thưởng đè dòng %s ở %s: %s %s"%[scene,extent,rows,area])
				for i in rows.size()-1:
					check(rows[i].end.y<=rows[i+1].position.y,"hai dòng thưởng đè nhau ở %s: %s"%[extent,rows])
		check(gains.active.size()==4 and gains.active[-1].get("start")==340.0,"tắt Auto Train mà chữ thưởng không về chỗ cũ ở %s"%extent)
		ui.free()
	root.size = before

func check_notice_cost():
	var ui = window(full())
	var box = ui.notifications
	ui.layout(Vector2(root.size))
	box._process(0)
	check(ui.surveyed.is_empty() and not box.is_processing(),"không có câu nào mà vẫn tìm chỗ")
	box.push("Một câu")
	box._process(0)
	var spots:Array = box.avoid
	var row:Array = box.drawn
	ui.survey_at = Time.get_ticks_msec()+60000
	for i in 5:
		ui.layout(Vector2(root.size))
		box._process(0.01)
	check(is_same(box.avoid,spots) and is_same(box.drawn,row),"đứng yên mà vẫn tính lại chỗ hay đo lại chữ")
	ui.monster_face.show()
	box._process(0.01)
	check(not is_same(box.avoid,spots) and box.avoid.size()==spots.size()+1,"có mục tiêu mà chưa tính lại chỗ")
	spots = box.avoid
	ui.hotkeys.show()
	box._process(0.01)
	check(not is_same(box.avoid,spots),"mở cửa sổ mà chưa tính lại chỗ")
	spots = box.avoid
	ui.survey_at = 0
	box._process(0.01)
	check(not is_same(box.avoid,spots),"quá hạn mà chưa tính lại chỗ")
	ui.free()

# Lòng nét mực phủ hết mọi dòng của tên nhiệm vụ (KiemTheMobile#409).
func check_quest_stroke():
	var ui = window(main_art())
	var mini = ui.team.mini
	for text in ["Ngắn","[Chính] Mang Ngân Phiếu Về Cho Bất Động","[Phụ] Truy Tìm Tung Tích Của Những Tên Truy Binh Thát Đát Ở Ngoài Thành Phượng Tường Phủ","i ".repeat(120)]:
		var card:Button = mini.make_task({"db":1,"title":text,"detail":"Việc","progress":"","done":false,"goal":null})
		var title:RichTextLabel = card.get_child(1)
		var cores:Array = mini.lines(title)
		check(cores.size()==title.get_line_count() and range(cores.size()).all(func(i): return cores[i].size.x>=title.get_line_width(i) and cores[i].position.x<=title.position.x),
			"nét mực không phủ hết tên \"%s\": %s"%[text,cores])
		check(cores.all(func(core): return core.end.x+33<=mini.tasks.size.x),"tên nhiệm vụ không chừa phần xơ của nét mực: %s"%[cores])
		check(card.get_child(0).draw.get_connections().size()==1,"tên nhiệm vụ không có nét mực")
	# Loại nhiệm vụ là dòng nhỏ riêng, tên trong nội dung không còn ngoặc vuông, màu dịu mà vẫn đọc được trên giấy (KiemTheMobile#431).
	for row in [["[Chính] Sồ Phượng","[Chính]\nSồ Phượng"],["Tiếp theo: [Phụ] Truy Binh","Tiếp theo: [Phụ]\nTruy Binh"],["Không loại","Không loại"]]:
		var card:Button = mini.make_task({"db":-1 if "Tiếp" in row[0] else 1,"title":row[0],"detail":"Tìm <color=red>[Bạch Thu Lâm]</color> ở <color=#00ff2a>Tân thủ thôn</color> [2]","progress":"1/1","done":true,"goal":null})
		var fields:Array = card.get_children().filter(func(node): return node is RichTextLabel)
		var words:Array = fields.map(func(field): return field.get_parsed_text())
		check(words==[row[1],"Tìm Bạch Thu Lâm ở Tân thủ thôn [2]","Tiến độ: 1/1"],"chữ trong bảng nhiệm vụ: %s"%[words])
		var tones:Array = RegEx.create_from_string("color=#(\\w+)").search_all(fields[1].text).map(func(tag): return Color(tag.get_string(1)))
		check(tones.size()==2 and tones.all(func(tone): return tone.s<0.65 and Kit.contrast(tone)>=Kit.CONTRAST),"màu trong nội dung nhiệm vụ: %s"%[tones])
	ui.free()

# Danh sách dài hơn khung: thả tay ở mức nào cũng không có dòng chữ nào hiện một phần, và có mũi tên khi bên dưới còn chữ (KiemTheMobile#374).
func check_quest_list():
	var ui = main_screen(main_art())
	var mini = ui.team.mini
	mini.quests.button_pressed = true
	ui.team.mini_active(0,false)
	var arrow := func(): return mini.get("more")!=null and mini.more.visible
	var row := {"db":1,"id":1,"title":"[Phụ] Truy Tìm Tung Tích Truy Binh","detail":"Tiêu diệt Hải Tặc ở ngoài thành Phượng Tường rồi quay về gặp Bất Động để nhận thưởng","progress":"12/80","done":false,"goal":null}
	mini.update_tasks([row,row.merged({"db":2,"title":"Ngắn","done":true},true),row.merged({"db":3,"detail":"Gặp Bất Động"},true)])
	for i in 3:
		await process_frame
	var bar:ScrollBar = mini.tasks.get_v_scroll_bar()
	check(bar.max_value>bar.page+100,"danh sách thử chưa dài hơn khung")
	for level in range(0,int(bar.max_value-bar.page)+30,3):
		mini.tasks.scroll_started.emit()
		mini.tasks.scroll_vertical = level
		check(absf(shown(mini.tasks).size.y-237*mini.scale.y)<1,"đang kéo mà khung bị thu lại")
		mini.tasks.scroll_ended.emit()
		if mini.get("glide"):
			mini.glide.custom_step(1)
		await process_frame                                      # ScrollContainer dời nội dung ở cuối khung hình
		ui.team.mini_active(0,false)
		var seen := shown(mini.entries)
		var cut := []
		var below := false
		var tall := 0.0
		for card in mini.entries.get_children():
			for field in card.get_children().filter(func(node): return node is RichTextLabel):
				for i in field.get_line_count():
					var line:Rect2 = field.get_global_transform()*Rect2(0,field.get_line_offset(i)+7,10,field.get_line_height(i)-7)
					if line.position.y<seen.end.y-0.5 and line.end.y>seen.position.y+0.5:
						tall += line.size.y
						if line.position.y<seen.position.y-0.5 or line.end.y>seen.end.y+0.5:
							cut.append("%s dòng %d"%[field.get_parsed_text().left(12),i])
					below = below or line.end.y>seen.end.y+0.5
		check(cut.is_empty(),"cuộn %d điểm thì cắt ngang chữ: %s"%[level,cut])
		check(tall>90*mini.scale.y,"cuộn %d điểm thì khung gần như trống"%level)
		check(absf(seen.position.y-mini.frame.global_position.y-31*mini.scale.y)<1,"cuộn %d điểm thì đầu khung hở %s"%[level,seen])
		check(arrow.call()==below,"cuộn %d điểm: mũi tên báo còn nhiệm vụ sai"%level)
		# Chỗ khung bỏ trống vẫn kéo được, như chỗ có chữ.
		check(mini.tasks.is_ancestor_of(under(mini.tasks,Vector2(180,235))) or under(mini.tasks,Vector2(180,235))==mini.tasks,"cuộn %d điểm: đáy khung không nhận chạm"%level)
	mini.update_tasks([row.merged({"title":"Ngắn","detail":"Việc"},true)])
	for i in 3:
		await process_frame
	ui.team.mini_active(0,false)
	check(not arrow.call() and shown(mini.entries).encloses(mini.entries.get_child(0).get_child(1).get_global_rect()),"một nhiệm vụ ngắn mà bị che hoặc có mũi tên")
	ui.free()

# Node nhận chạm ở một điểm tính theo node cho trước.
func under(node:Control,point:Vector2) -> Control:
	var move := InputEventMouseMotion.new()
	move.position = node.get_global_transform()*point
	move.global_position = move.position
	root.push_input(move,true)
	return root.gui_get_hovered_control()

# Phần của node còn lại sau khi mọi khung cha cắt.
func shown(node:Control) -> Rect2:
	var rect := node.get_global_rect()
	var parent := node.get_parent()
	while parent is Control:
		if parent.clip_contents:
			rect = rect.intersection(parent.get_global_rect())
		parent = parent.get_parent()
	return rect

# Nút đóng và cột nút thao tác giữ chỗ so với khung. Màu thuộc tính vẫn khác nhau và đọc được trên giấy.
const TONES := {"đỏ":"ff2929","vàng":"ffff1a","cam":"ffac47","xanh lá":"2df600","ngọc":"05ffe6","lam":"057aff","tím":"ff4de4","xám":"c2c2c2","trắng":"ffffff"}

# Ba vai trò chữ của thẻ chi tiết (KiemTheMobile#447). Gói thiếu font nào thì chỉ vai trò đó lùi về font đang có.
func check_letters():
	var bytes:PackedByteArray = ThemeDB.fallback_font.data
	var card := {"name":"Liên +14","title":"Liên","forge":14,"icon":"","color":Color.YELLOW,"quality":"yellow","units":18,"author":"","unmet":false,"price":"Giá bán: 1 Bạc","coin":1,
		"tags":[{"text":"Đã khóa","is_type":false}],"sections":[{"kind":"wealth","title":"Tài phú","value":"32.1","rows":[]},
			{"kind":"attributes","title":"Thuộc tính","value":"","rows":[{"text":"Né tránh","value":"+250 điểm","tint":"ffffff","change":0}]}]}
	for missing in ["","TheMuc","The"]:
		var fonts := letters()
		for name in ["The","TheMuc","TheDam"]:
			if name!=missing:
				fonts["ChiTangBong-%s.ttf"%name] = bytes
		var ui = window(Pack.read({"font":pack("font",fonts),"chung":pack("chung",art())}))
		ui.layout(Vector2(root.size))
		var tip = ui.item_details
		tip.display({"main":card,"other":{},"actions":[]},{},{})
		await process_frame
		var plain:Font = tip.kit.font(tip.kit.TEXT if missing=="The" else "font/ChiTangBong-The")
		var slanted:Font = tip.kit.font("font/ChiTangBong-TheDam")
		var upright:Font = slanted if missing=="TheMuc" else tip.kit.font("font/ChiTangBong-TheMuc")
		var wanted := {"Liên":slanted,"+14":slanted,"Giá bán: 1 Bạc":slanted,"32.1":slanted,"+250 điểm":slanted,"Tài phú":upright,"Thuộc tính":upright,"Đã khóa":plain,"Né tránh:":plain}
		for node in tip.cards[0].box.find_children("*","",true,false):
			var text:String = node.text if node is Label else node.get_parsed_text() if node is RichTextLabel else ""
			if wanted.has(text):
				var used:Font = node.get_theme_font("font" if node is Label else "normal_font")
				check(used==wanted[text],"thiếu \"%s\": chữ \"%s\" sai font"%[missing,text])
				wanted.erase(text)
		for row in tip.cards[0].body.pages.reduce(func(all,page): return all+page.texts,[]):
			if wanted.has(row.text):
				check(tip.cards[0].skin.font(row.role)==wanted[row.text],"thiếu \"%s\": chữ \"%s\" sai font"%[missing,row.text])
				wanted.erase(row.text)
		check(wanted.is_empty(),"không thấy chữ %s"%[wanted.keys()])
		ui.free()
	# Viên nhãn dùng font của các bảng khi gói có, chỉ viên nhãn thôi. Gói không có thì như trên.
	var face := FontFile.new()
	face.data = bytes
	var tip = preload("res://src/ui/item_details.gd").new()
	root.add_child(tip)
	var fonts := letters()
	for name in ["The","TheMuc","TheDam"]:
		fonts["ChiTangBong-%s.ttf"%name] = bytes
	var view = window(Pack.read({"font":pack("font",fonts),"chung":pack("chung",art())}))
	var passed := false
	for work in view.windows(view.pictures,{},{"mail_box":{"font":face}}):
		if work[0]==view.item_details:
			passed = work[2]==[view.pictures,face]
	check(passed,"khung chi tiết không nhận font của các bảng")
	tip.dress(view.pictures,face)
	tip.display({"main":card,"other":{},"actions":[]},{},{})
	var count := 0
	for row in tip.cards[0].body.pages.reduce(func(all,page): return all+page.texts,[]):
		count += int(row.text=="Đã khóa")
		check((tip.cards[0].skin.font(row.role)==face)==(row.text=="Đã khóa"),"font của bảng sai chỗ: \"%s\""%row.text)
	check(count==1,"không thấy viên nhãn")
	tip.free()
	view.free()

func check_details():
	var row := {"name":"Long Vân Kiếm +8","icon":"món","color":Color("ff8e3d"),"quality":"orange","units":15,"author":"Người chế","unmet":true,"price":"Giá bán: 1 Bạc",
		"lines":TONES.keys().map(func(key): return [key,TONES[key]])+[["","ffffff","Độ bền: <color=#ff2929>28/100</color> <color=#ffff1a>+65</color>"]]}
	var data := {"main":row,"other":row.merged({"quality":"","units":0},true),"actions":[{"label":"Trang bị","intent":{"op":"wear"}},{"label":"Vứt bỏ","intent":{"op":"discard"}}]}
	var found := []
	for kit in [{},full()]:
		var ui = window(kit)
		ui.layout(Vector2(root.size))
		var tip = ui.item_details
		tip.display(data,{},{})
		await process_frame
		found.append([tip.close.position,tip.close.size,tip.actions.position,tip.cards[0].box.size.x]+tip.actions.get_children().map(func(node): return node.get_rect()))
		if kit:
			check(tip.cards[0].backing.texture==tip.kit.image(Kit.RIMS[4]) and tip.cards[1].backing.texture==tip.kit.image(Kit.RIMS[0]),"viền phẩm chất ở chi tiết")
			var shades := TONES.values().map(func(tone): return tip.cards[0].Look.tone(Color(tone)))
			for i in shades.size():
				check(Kit.contrast(shades[i])>=Kit.CONTRAST,"màu %s khó đọc"%TONES.keys()[i])
				for j in i:
					var gap := Vector3(shades[i].r-shades[j].r,shades[i].g-shades[j].g,shades[i].b-shades[j].b).length()
					check(gap>0.15,"màu %s và %s lẫn nhau: %.2f"%[TONES.keys()[i],TONES.keys()[j],gap])
			tip.actions.get_child(1).pressed.emit()
			check(ui.drain()==[{"op":"discard"}] and not tip.visible,"nút thao tác của chi tiết món")
		ui.free()
	await check_letters()
	check(found[0]==found[1],"nút ở chi tiết món đổi chỗ: %s"%[found])
	# Thẻ dài phải cuộn: đáy khung nằm giữa hai dòng, không cắt ngang chữ (KiemTheMobile#431).
	for size in [0,1,2,3]:
		var ui = window(full())
		ui.layout(Vector2(root.size))
		var tip = ui.item_details
		var long := row.duplicate()
		long.lines = range(40+size).map(func(i): return ["","ffffff","Dòng thứ %d "%i+"chữ ".repeat(i%7*size)])
		tip.display({"main":long,"other":{},"actions":[]},{},{})
		await process_frame
		var content = tip.cards[0].body
		var ends:Array = content.stops
		var bottom:float = content.size.y
		check(content.bottom>content.size.y and ends.any(func(top): return absf(bottom-top)<=0.5),"đáy thẻ cắt ngang dòng: %s, các dòng %s"%[bottom,ends.slice(-28,-18)])
		# Cuộn rồi thả tay ở đâu thì cũng dừng giữa hai dòng, cả mép trên lẫn mép dưới.
		var bar:VScrollBar = content.get_v_scroll_bar()
		var foot:float = tip.cards[0].footer.position.y
		for part in [0.21,0.37,0.5,0.64,0.83,1.0,0.0]:
			bar.value = (bar.max_value-bar.page)*part
			await create_timer(0.4).timeout
			var both := [bar.value,bar.value+content.size.y]
			var cut := both.filter(func(y): return y>1 and y<bar.max_value-1 and not ends.any(func(top): return absf(y-top)<=0.5))
			check(cut.is_empty(),"cuộn tới %d%% thì cắt ngang dòng ở %s, các dòng %s"%[part*100,cut,ends.filter(func(top): return cut.any(func(y): return absf(y-top)<60))])
			check(tip.cards[0].footer.position.y==foot and content.position.y+content.size.y<=foot,"cuộn mà chân thẻ đổi chỗ")
			check(part<1 or absf(both[1]-bar.max_value)<=1,"cuộn hết mà chưa thấy dòng cuối")
			check(part>0 or bar.value==0,"cuộn về đầu mà chưa thấy dòng đầu")
		ui.free()

# Font nghiêng có nét cuối nhô ra ngoài bề ngang đo được: ô cắt chữ phải chừa chỗ, phép đo phải tính cả phần đó.
func check_tails():
	var kit = Kit.new(full())
	var font:Font = kit.font(kit.TEXT)
	var width := font.get_string_size("30/100",HORIZONTAL_ALIGNMENT_LEFT,-1,30).x
	check(Kit.Fit.points(font,"30/100",Vector2(width+30*Kit.TAIL-1,60),30,10,false)<30
		and Kit.Fit.points(font,"30/100",Vector2(width+30*Kit.TAIL+1,60),30,10,false)==30,"phép đo quên nét cuối nhô ra")
	var spare := ceilf(30*Kit.TAIL)
	for node in [RichTextLabel.new(),Label.new()]:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		kit.write(node,kit.TEXT,30)
		check(node.get_theme_stylebox("normal").content_margin_right==spare,"chữ căn phải không chừa nét cuối: %s"%node.get_class())
		node.free()
	var ui = window(full())
	ui.layout(Vector2(root.size))
	var toast = ui.notifications
	toast.push("Nhận thưởng chúc phúc thành công, danh vọng chúc phúc tăng 1 điểm! ".repeat(2))
	toast.arrange()
	var node:RichTextLabel = toast.messages[0].node
	var bottom:float = toast.board.size.y-node.get_rect().end.y
	check(node.get_line_count()>1 and bottom>=node.size.y/node.get_line_count()*0.12,"dòng cuối của dải báo chạm viền: %s/%s"%[bottom,node.size.y])
	ui.free()
	ui = window(whole())
	var auto = ui.auto_panel
	var title := "Bôn Lôi Toàn Long Thương Trấn Phái"
	var saved := {1:{12:-1,13:-1},2:{},3:{},4:[]}
	for field in auto.fields:
		saved[field[0]][field[1]] = false if field[2] is CheckBox else 0
	saved[1][11] = [-1,-1,-1,-1,-1]
	saved[3][4] = [-1,-1,-1,-1,-1]
	auto.open(saved,{"skills":[{"id":1,"title":title,"icon":[]}]})
	auto.show_choices(auto.slots[0])
	check(auto.grid.get_child(0).text=="Bỏ trống" and auto.grid.get_child(0).icon!=null and is_new(auto.grid.get_child(0).icon,auto.kit),"mục Bỏ trống của bảng Tự Đánh thiếu hình")
	for option in auto.grid.get_children().filter(func(choice): return choice.text==title):
		var room:Vector2 = option.custom_minimum_size
		var lines := font.get_multiline_string_size(title,HORIZONTAL_ALIGNMENT_CENTER,room.x-26,option.get_theme_font_size("font_size"))
		check(option.autowrap_mode!=TextServer.AUTOWRAP_OFF and lines.x<=room.x and lines.y<=room.y,"tên chiêu ở bảng chọn không vừa ô: %s"%lines)
		title = ""
	check(title=="","bảng chọn chiêu không có ô cần kiểm")
	ui.free()

# Đồng khóa, bạc khóa luôn có ổ khóa để phân biệt với đồng, bạc thường, kể cả hình nằm trong dòng chữ.
func check_bound_coins():
	var kit = Kit.new(full())
	var coins:Dictionary = kit.coins()
	for pair in [["token_Icon_Gold","token_Icon_GoldKhoa","chung/dong"],["token_Icon_Bac","token_Icon_BacKhoa","chung/bac"]]:
		var bound = coins[pair[1]]
		check(coins[pair[0]]==kit.image(pair[2]) and bound!=coins[pair[0]] and bound.lock==kit.image("chung/khoa") and bound.coin==coins[pair[0]],"ổ khóa: %s"%pair[1])
		check(bound.get_size().x>0 and bound==kit.bound(pair[2]),"hình tiền khóa phải dùng chung")
	var bare := Kit.new(read(art("khoa")))
	check(bare.bound("chung/dong")==bare.image("chung/dong"),"thiếu hình ổ khóa thì dùng hình đồng")
	var ui = window(whole())
	var fill:Dictionary = ui.tokens.window.coins if ui.tokens.window else ui.tokens.coins
	check(not fill or fill.token_Icon_GoldKhoa!=fill.token_Icon_Gold,"Kỳ Trân Các: đồng khóa thiếu ổ khóa")
	ui.free()

# Hạng server gửi từ 0: ba người đầu có huy chương vàng, bạc, đồng, số không nằm dưới huy chương.
func check_medals():
	var ui = window(whole())
	var people = ui.people
	people.choose("rank",{})
	people.receive(50076,{1:range(5).map(func(i): return {2:i+1,3:"Tên %d"%i,4:1,6:9,7:1,8:i})+[{8:2}],2:0,3:5})
	var rows:Array = people.results.get_children()
	check(rows.size()==5 and people.own.text.ends_with("3/5"),"dòng xếp hạng: %d %s"%[rows.size(),people.own.text])
	for i in rows.size():
		var place:Label = rows[i].fields[0]
		var medal = place.get_child(0) if place.get_child_count() else null
		check(place.text==str(i+1) and (medal!=null)==(i<3),"hạng và huy chương ở dòng %d: %s"%[i,place.text])
		if medal and people.kit:
			check(medal.texture==people.kit.image(["hoat-dong/hang_1","hoat-dong/hang_2","hoat-dong/hang_3"][i]) and
				medal.get_rect().end.x<place.get_theme_stylebox("normal").content_margin_left,"huy chương sai hoặc che số ở dòng %d"%i)
	ui.free()

# Các chỗ sót của KiemTheMobile#348. Tài khoản GM có tên mang thẻ màu, chỉ khung mục tiêu và đầu nhân vật vẽ màu đó.
const GM := "<color=#0486dc>[GM]</color> Punity180"

func texts(node:Node) -> Array:
	var found := []
	for child in node.find_children("*","",true,false):
		if (child is Label or child is Button or child is RichTextLabel) and child.text:
			found.append(child.text)
	return found

# Ba khung cuộn trên màn chính phải thấy trọn dòng đầu và dòng cuối.
func check_hud_letters():
	var kit = Kit.new(whole())
	var chat := preload("res://src/ui/mini_chat.gd").new()
	root.add_child(chat)
	chat.dress(kit)
	for i in 5:
		chat.add_line("").text = "Chiến trường"
	await process_frame
	await process_frame
	var tall:float = kit.font(kit.TEXT).get_height(chat.LETTERS)
	var pitch:float = chat.rows[4].position.y-chat.rows[3].position.y
	var seen:float = chat.scroll.size.y-(2*pitch+chat.rows[4].size.y)     # âm: phần trên của dòng thứ ba bị cắt
	check(seen>=-tall*0.15,"chat nhỏ cắt dòng đầu: %.1f, dòng cao %.1f"%[seen,tall])
	chat.layout(Vector2(1920,1080))
	check(chat.paper.get_rect().end.y-chat.scroll.get_rect().end.y>=14 and chat.scroll.position.y-chat.paper.position.y>=12,"chữ chat nhỏ chạm viền: %s trong %s"%[chat.scroll.get_rect(),chat.paper.get_rect()])
	chat.free()
	var board := preload("res://src/ui/event_board.gd").new()
	root.add_child(board)
	board.dress(kit)
	board.content(["a","b","c","Hạng"])
	check(board.lines.reduce(func(sum,line): return sum+line.row.custom_minimum_size.y,0.0)<=board.scroll.size.y+0.1,"bảng sự kiện cắt dòng thứ tư")
	board.free()
	var strip := Strip.new()
	root.add_child(strip)
	strip.dress(kit)
	strip.refresh([{"icon":[],"timer":"29 ngày"}],{},0,Vector2(1280,720))
	await process_frame
	await process_frame
	var label:Label = strip.slots[0].label
	var points := label.get_theme_font_size("font_size")
	var wide := label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	check(label.get_global_rect().get_center().x-wide/2*strip.scale.x>=strip.get_global_rect().position.x and wide<=label.size.x,"thời gian hiệu ứng bị cắt đầu")
	strip.free()

# Mọi câu hỏi, câu báo ghép tên người chơi đọc được tên GM mà không lộ thẻ màu.
func check_questions(ui):
	var prompts := []
	var tips := []
	var trade := preload("res://src/infra/network/trade.gd").new()
	trade.receive("11:7:9:1",9,{7:{2:GM}},prompts,tips)
	var duel := preload("res://src/infra/network/duel.gd")
	for code in [50034,50036,50037]:
		duel.notify(code,7,GM,prompts,tips)
	var guild := preload("res://src/infra/network/guild.gd").new()
	guild.invitation(50116,"7:%s:5:A"%GM,{6:5,38:1},prompts)
	guild.invitation(50118,"7:%s:5:A"%GM,{6:0,39:1},prompts)
	var field := preload("res://src/game/field.gd").new()
	root.add_child(field)
	field.nearby_ids = {7:true}
	field.tables = {"rules":{str(field.map_id):{"FreePK":false}}}
	prompts.append(field.confirm_fight({"name":GM,"role":7,"points":0}))
	field.free()
	check(prompts.size()==5 and tips.size()==2,"thiếu câu hỏi: %d, %d"%[prompts.size(),tips.size()])
	var question := preload("res://src/ui/message_box.gd").new()
	root.add_child(question)
	for row in prompts:
		question.present(row)
		var asked:String = question.rich.get_parsed_text() if question.rich.visible else question.content.text
		check("[GM] Punity180" in asked and "<" not in asked,"câu hỏi còn thẻ màu: "+asked)
		question.dismiss()
	question.free()
	ui.family.selected = {1:7,2:GM,3:GM}
	for action in ["admit","kick","appoint"]:
		ui.family.confirm_action(action,1)
		var box = ui.family.popup.dialog
		check("[GM] Punity180" in box.rich.get_parsed_text() and "<" not in box.rich.get_parsed_text(),"gia tộc %s còn thẻ màu: %s"%[action,box.rich.get_parsed_text()])
		ui.family.popup.close()
	ui.family.selected = {}
	ui.team.display_invitation({"id":7,"name":GM})
	check("[GM] Punity180" in ui.team.dialog.rich.get_parsed_text() and "<" not in ui.team.dialog.rich.get_parsed_text(),"lời mời đội còn thẻ màu")
	ui.team.display_invitation({})
	for tip in tips+["%s đã rời nhóm."%GM,"%s muốn kết hảo hữu với bạn!"%GM]:
		ui.notifications.push(tip)
		var said:String = ui.notifications.messages[-1].node.get_parsed_text()
		check("[GM] Punity180" in said and "<" not in said,"câu báo còn thẻ màu: "+said)
	ui.notifications.reset()

# Ô nhập và khung chat hiện tên, server nhận lại đúng tên gốc.
func check_whisper(chat):
	chat.append({1:GM,2:"Một",3:"Chào",4:5})
	check("[GM] Punity180: Chào" in chat.preview.rows[-1].get_parsed_text() and "<" not in chat.preview.rows[-1].get_parsed_text(),"khung chat còn thẻ màu: "+chat.preview.rows[-1].get_parsed_text())
	chat.whisper(GM)
	check(chat.target.text=="[GM] Punity180" and "<" not in chat.channel.text,"ô nhắn mật còn thẻ màu")
	chat.toggle_picker()
	check("<" not in chat.choices[7].text+chat.recipient.text,"chọn kênh mật còn thẻ màu")
	chat.confirm_private()
	chat.draft.text = "Ở đâu?"
	chat.events.clear()
	chat.submit()
	check(chat.events.size()==1 and chat.events[0].to==GM and chat.last_private==GM,"tên gửi lại server bị đổi: %s"%[chat.events])
	chat.target.text = "Một"
	chat.draft.text = "Ở đâu?"
	chat.events.clear()
	chat.submit()
	check(chat.events[0].to=="Một","gõ tên khác mà vẫn gửi người cũ")
	chat.reset()
	chat.panel.hide()

func check_leftovers():
	var ui = window(whole())
	ui.layout(Vector2(root.size))
	var people = ui.people
	people.other({1:4002,2:GM,4:3,5:180,34:-1,24:2,11:0,6:0,8:0,38:0,39:0},{},{})
	ui.nearby.display({"near":[{"slot":0,"id":4000,"name":GM,"kind":"","school":"","element":1,"level":180}],"enemies":[{"id":4000,"name":GM,"picture":0}]})
	ui.board.chart.receive(50064,{1:[{1:1,2:GM,3:180,4:2,5:12,6:34,7:5,8:"Kim"},{1:1}],2:1,3:1})
	ui.trade.display({"open":true,"available":5,"ticket":1,"name":GM,"confirmed":true,"other":true,"fixed":false,"ready":true,"full":false,
		"labels":["0","0","0"],"mine":{"capacity":1,"slots":{}},"theirs":{"capacity":1,"slots":{}},"bag":{"capacity":1,"slots":{}}})
	for part in [people.commands,ui.nearby.rows,ui.nearby.enemies,ui.board.chart,ui.trade]:
		var words := texts(part).filter(func(text): return "Punity180" in text)
		check(words.size()>0 and words.all(func(text): return "<" not in text and "[GM] " in text),"tên GM còn thẻ màu: %s %s"%[part.name,words])
	ui.trade.hide()
	ui.board.chart.reset()
	people.panel.hide()
	check_questions(ui)
	check_whisper(ui.chat)
	ui.update_launchers()
	var ready_to_ride:bool = ui.mount.visible
	ui.bag.show()
	check(ready_to_ride and not ui.mount.visible,"nút ngựa đè Hành Trang")
	ui.bag.hide()
	check(ui.mount.visible,"đóng Hành Trang mà nút ngựa không về")
	var modes = ui.profile.modes
	var close:Button = modes.get_children().filter(func(child): return child is Button and child not in modes.options)[0]
	check(Rect2(Vector2.ZERO,modes.size).encloses(close.get_rect()) and not modes.options.any(func(option): return option.get_rect().intersects(close.get_rect())),"nút đóng ngoài bảng PK: %s"%close.get_rect())
	for tab in ui.level_up.tabs:
		var tint:Color = Kit.PAPER.lerp(tab.get_theme_color("font_disabled_color"),tab.get_theme_color("font_disabled_color").a)
		check(Kit.contrast(Color(tint,1))>=Kit.CONTRAST and tab.has_theme_icon_override("radio_unchecked_disabled") and tab.has_theme_icon_override("radio_checked_disabled"),"Loại 1, Loại 2 lúc khóa khó đọc")
	ui.free()

# Bản đồ nhỏ nằm sát góc trên phải, vùng bấm đi theo hình, các mảnh quanh nó không đè nhau (KiemTheMobile#309).
func check_corner():
	var before := root.size
	for extent in [Vector2i(1280,800),Vector2i(1280,720),Vector2i(1600,720),Vector2i(1280,1066)]:
		root.size = extent
		for margin in [0.0,42.0]:
			for look in [[{},false],[main_art(),false],[main_art(),true]]:
				var ui = main_screen(look[0])
				if look[1]:                                  # cụm nhân vật thu gọn (KiemTheMobile#429)
					ui.fold_role(true)
				var data:Dictionary = SCREEN.duplicate(true)
				data.margin = margin
				data.effects = range(12).map(func(i): return {"icon":TILES.buff,"timer":"1:00","id":i})
				ui.layout(Vector2(extent),margin)
				ui.profile.update_mode(0,0,ui.hud.textures,margin)
				ui.radar.refresh({"focus":Vector2.ZERO,"allowed":true,"rows":[],"tasks":{},"sources":{}},{},{},{},1,0)
				ui.network_info(888,1,59.8,50)
				ui.board.accept(50063,{1:20,2:1})
				ui.board.accept(50061,{1:"Tống Kim",2:"TIME|60",3:["Hạng 1","Hạng 2"]})
				ui.hud.refresh_effects(data.effects,margin)
				await process_frame
				ui.draw_state(data)
				await process_frame
				var plaque:Rect2 = ui.radar.plaque()
				var pieces := {"bản đồ":ui.radar.get_global_rect(),"biển tên":plaque,"thu gọn bản đồ":ui.radar.fold.get_global_rect(),"ping":ui.network.get_global_rect(),
					"thu gọn nút":ui.top_functions.fold.get_global_rect(),"mục tiêu":ui.nearby.target.get_global_rect(),"hiệu ứng":ui.hud.strip.get_global_rect(),
					"theo dõi sự kiện":ui.board.panel.get_global_rect(),"nút sự kiện":ui.board.launch.get_global_rect(),
					"nút tải gói":Rect2(ui.resource_bonus.launch.global_position,ui.resource_bonus.launch.size*ui.resource_bonus.launch.scale)}
				for index in ui.top_functions.buttons.size():
					pieces["chức năng %d"%index] = ui.top_functions.buttons[index].get_global_rect()
				pieces.merge(around_edges(ui,margin))
				ui.team.mini_active(int(margin),false)
				pieces["nhiệm vụ"] = Rect2(ui.team.mini.global_position,Vector2(ui.team.mini.frame.position.x+ui.team.mini.frame.size.x,ui.team.mini.frame.position.y+ui.team.mini.frame.size.y)*ui.team.mini.scale)
				var names := pieces.keys()
				for key in names:
					check(Rect2(Vector2.ZERO,extent).encloses(pieces[key]),"%s ra ngoài màn %s, lề %d: %s"%[key,extent,margin,pieces[key]])
				# Nút tròn: đo từ tâm tới mép của mảnh kia.
				var circles := {"cần điều khiển":[Vector2(margin,extent.y)+Vector2(300,-300)*ui.team.launcher.scale.x,175*ui.team.launcher.scale.x]}
				for i in ui.hud.skill_bar.cells.size():
					if ui.hud.skill_bar.cells[i].size()==2:
						circles["kỹ năng %d"%i] = ui.hud.skill_bar.cells[i]
				for key in circles:
					var spot:Vector2 = circles[key][0]
					for other in names:
						if other in ["tự đánh","lên ngựa","khinh công"]:
							continue                             # hình thoi, bottom_bar.gd đo riêng
						check(spot.distance_to(spot.clamp(pieces[other].position,pieces[other].end))>=circles[key][1]-1,"%s đè %s ở %s, lề %d"%[key,other,extent,margin])
				for i in names.size():
					for other in names.slice(i+1):
						if names[i]=="theo dõi sự kiện" and other=="nhiệm vụ":
							continue                             # cùng một chỗ, bảng này hiện thì bảng kia ẩn
						check(not pieces[names[i]].grow(-1).intersects(pieces[other]),"%s đè %s ở %s, lề %d: %s %s"%[names[i],other,extent,margin,pieces[names[i]],pieces[other]])
				check(extent.x-margin-plaque.end.x<12 and ui.radar.position.y<20,"bản đồ nhỏ chưa ở góc trên phải")
				for point in [ui.radar.get_global_rect().get_center(),plaque.get_center()]:
					check(ui.radar.hits_map(point,Vector2(extent)),"chạm vào bản đồ nhỏ không ăn")
				check(not ui.radar.hits_map(Vector2(extent.x/2.0,48),Vector2(extent)),"vùng bấm bản đồ còn ở chỗ cũ")
				ui.free()
	root.size = before

# Các mảnh còn lại của HUD, theo điểm của màn.
func around_edges(ui,margin:float) -> Dictionary:
	var hud = ui.hud
	var factor:float = ui.team.launcher.scale.x
	var place := func(box:Rect2): return Rect2(box.position*factor+Vector2(margin,0),box.size*factor)
	var bottom = ui.bottom
	var role := {"chân dung":hud.meters.FACE,"cấp":hud.LEVEL,"tên":hud.NAME}
	if hud.compact:
		role = {"chân dung":hud.meters.SMALL,"tên và cấp":hud.SMALL_NAME.grow_individual(0,0,hud.SMALL_LEVEL.x+14,0)}
	role["ba thanh"] = hud.gauge_box(0).merge(hud.gauge_box(2))
	var pieces := {}
	for key in role:
		pieces[key] = place.call(role[key])
	if ui.team.launcher.visible:
		pieces["đội ngũ"] = ui.team.launcher.get_global_rect().grow(-12*factor)    # hình thấp hơn vùng chạm
	if ui.profile.fold.visible:
		pieces["thu gọn nhân vật"] = Rect2(ui.profile.fold.global_position,ui.profile.fold.size*factor)
		check(hud.cluster().grow(1).encloses(ui.profile.arrow.get_global_rect()) or not hud.compact,"nút mở lại nằm ngoài dải")
	pieces.merge({"chế độ PK":ui.profile.mode.get_global_rect(),"tu luyện":bottom.sit.get_global_rect(),"hảo hữu":bottom.quick.friends.get_global_rect(),
		"bang hội":bottom.quick.guild.get_global_rect(),"lân cận":bottom.nearby,"khóa":bottom.lock_move.get_global_rect(),
		"nút chat":ui.chat.preview.launcher.get_global_rect(),"khung chat":ui.chat.preview.background.get_global_rect(),
		"vật phẩm nhanh":ui.quick_items.bar.get_global_rect(),"tự đánh":bottom.config_area,"lên ngựa":bottom.mount_area,
		"khinh công":bottom.jump.get_global_rect(),"menu":bottom.toggle.get_global_rect()})
	for cell in hud.skill_bar.cells:
		if cell.size()>2:
			pieces["cột nút %d"%pieces.size()] = cell[2]
	return pieces

# Server gửi chữ đậm, nghiêng: cỡ và font phải theo phần chữ thường. Ô rich_text.gd bỏ hết thẻ đậm nên không cần.
func check_styles():
	for kit in [{},whole()]:
		var ui = window(kit)
		ui.layout(Vector2(root.size))
		ui.notifications.push("<b>Đậm</b>")
		for node in ui.find_children("*","RichTextLabel",true,false):
			if node.get_script() or not node.bbcode_enabled:
				continue
			var sizes := Kit.Markup.SIZES.map(func(key): return node.get_theme_font_size(key))
			check(sizes.all(func(points): return points==sizes[0]),"cỡ chữ đậm khác chữ thường: %s %s"%[ui.get_path_to(node),sizes])
			if node.get_theme_font("normal_font")!=ThemeDB.fallback_font and node.has_theme_font_override("normal_font"):
				check(["bold_font","italics_font","bold_italics_font"].all(func(key): return node.has_theme_font_override(key)),"chữ đậm dùng font khác: %s"%ui.get_path_to(node))
		ui.free()
	# Dải chạy ngang nhường chỗ cho bảng đang mở, đóng bảng thì chạy lại.
	var ui = window(whole())
	ui.update_launchers()
	var box = ui.notifications
	box.broadcast("Boss")
	box._process(0.1)
	check(box.marquee.visible,"dải chạy ngang không hiện")
	for panel in [ui.bag,ui.dialogue,ui.auto_panel.panel,ui.profile.panel]:
		panel.show()
		box._process(0.1)
		check(not box.marquee.visible,"dải chạy ngang che %s"%panel.name)
		panel.hide()
		box._process(0.1)
		check(box.marquee.visible and box.caption.get_parsed_text()=="Boss","đóng bảng mà tin không chạy lại")
	ui.free()

func check_colors():
	for tone in ["ffff00","ffeb04","24c1ff","66daf4","00ff00","47b9ff","0acaff","ffffff","ff2929","ffbf29"]:
		check(Kit.contrast(Kit.shade(Color(tone)))>=Kit.CONTRAST,"màu %s khó đọc trên giấy"%tone)
	for tone in ["b000ff","ff0a0a","00ff00","ffffff"]:
		check(Kit.contrast(Kit.lift(Color(tone)),Kit.SLATE)>=Kit.CONTRAST,"màu %s khó đọc trên nền mực"%tone)
	check(Kit.contrast(Kit.INK)>=7 and Kit.contrast(Kit.ACCENT)>=Kit.CONTRAST,"màu chữ chính")
	check(Kit.on_paper("a[color=#24c1ff]b[/color][b]c[/b]").ends_with("]b[/color][b]c[/b]"),"giữ nguyên các thẻ khác")

func solid(color:Color,extent:=Vector2i(64,64)) -> Image:
	var picture := Image.create_empty(extent.x,extent.y,false,Image.FORMAT_RGBA8)
	picture.fill(color)
	return picture

# Nhóm thay theo từng món: hình mới màu đỏ, hình cũ màu xanh.
func fresh(group:String,names:Array,broken:="") -> Dictionary:
	var files := {}
	var sizes := {}
	for name in names:
		sizes[name] = {"rong":64,"cao":64}
		files[name+".webp"] = "hỏng".to_utf8_buffer() if name==broken else solid(Color.RED).save_webp_to_buffer()
	files["ui.json"] = JSON.stringify({"schema":Pack.SCHEMA,"mon":sizes}).to_utf8_buffer()
	return Pack.read({group:pack(group,files)})

func old_art() -> Dictionary:
	return {"skill_icons":ImageTexture.create_from_image(solid(Color.BLUE,Vector2i(256,64))),
		"Male_1":ImageTexture.create_from_image(solid(Color.BLUE)),"Male_2":ImageTexture.create_from_image(solid(Color.BLUE))}

# Bản vẽ giả của headless không giữ điểm ảnh thay vào sau, nên hỏi hình có thuộc bộ mới không. Màu thì check_decoding() soi.
func is_new(picture:Texture2D,kit) -> bool:
	return kit!=null and kit.made.keys().any(func(key): return key is String and kit.made[key]==picture)

# Hình giải nén ở luồng nền: cỡ có ngay và không đổi về sau, xong thì đúng hình, dở dang thì tắt được.
func check_decoding():
	for method in Kit.new({}).get_method_list():
		if method.name=="decode":
			check(method.args.all(func(value): return value.type!=TYPE_NIL and value.type!=TYPE_DICTIONARY),"decode() chạy ở nhiều luồng: tham số phải khai kiểu và không dùng chung từ điển")
	var wide := {}
	wide["ui.json"] = JSON.stringify({"schema":Pack.SCHEMA,"mon":{"a":{"rong":80,"cao":40},"b":{"rong":80,"cao":40}}}).to_utf8_buffer()
	wide["a.webp"] = solid(Color.RED,Vector2i(80,40)).save_webp_to_buffer()
	var cut:PackedByteArray = solid(Color.BLUE,Vector2i(80,40)).save_webp_to_buffer()
	for i in range(26,cut.size()):
		cut[i] = 0xff                                         # đầu file đúng cỡ, ruột hỏng
	wide["b.webp"] = cut
	var kit := Kit.new(Pack.read({"chung":pack("chung",wide)}))
	var shown := [kit.image("chung/a"),kit.upright_image("chung/a"),kit.icon("chung/a",20)]
	var jobs := kit.waiting.duplicate()
	var sizes := [Vector2(80,40),Vector2(40,80),Vector2(40,20)]
	var resized := [0]
	for picture in shown:
		picture.changed.connect(func(): resized[0] += 1)
	check(jobs.size()==3 and shown.map(func(picture): return picture.get_size())==sizes,"cỡ hình có ngay khi hỏi")
	kit.settle(["chung/a"])
	check(jobs.all(func(job): return job.image.get_pixel(20,20).r>0.9 and job.image.has_mipmaps()) and jobs[1].image.get_size()==Vector2i(40,80),"giải nén đúng hình")
	check(shown.map(func(picture): return picture.get_size())==sizes and resized[0]==0,"hình về thì cỡ đổi")
	check(kit.image("chung/b")!=null,"đầu file đúng thì chưa biết là hỏng")
	kit.settle(["chung/b"])
	check(kit.image("chung/b").get_size()==Vector2(80,40),"hình hỏng ruột thì để trống, không làm lệch cỡ")
	kit.made.clear()
	kit.image("chung/a")
	for i in 60:
		if kit.waiting or kit.active:
			await process_frame
	check(not kit.waiting and not kit.active and not process_frame.is_connected(kit.step),"giải nén nền phải tự xong và tự nghỉ")
	kit.made.clear()
	kit.image("chung/a")
	kit.step()
	kit = null                                               # đang giải nén dở mà bỏ bộ hình thì không treo, không báo lỗi

const TILES := {"708-1":[1.0,1.0,60.0,60.0],"709-1":[62.0,1.0,60.0,60.0],"buff":[124.0,1.0,60.0,60.0]}

# Đủ gói, thiếu món, hỏng món và thiếu gói, ở mọi chỗ vẽ icon kỹ năng và chân dung.
func check_replacements():
	var faces := fresh("chan-dung",["Male_1","Male_2"],"Male_2")
	for case in [["đủ gói",fresh("ky-nang",["708-1","709-1"]).merged(faces),[true,true,false]],
			["thiếu món",fresh("ky-nang",["708-1"]).merged(faces),[true,false,false]],
			["hỏng món",fresh("ky-nang",["708-1","709-1"],"709-1").merged(faces),[true,false,false]],
			["thiếu gói",{},[false,false,false]]]:
		var ui = preload("res://src/ui/view.gd").new()
		root.add_child(ui)
		var art := old_art()
		ui.open(art,{},case[1],TILES)
		check(is_new(art.Male_1,art.get("kit"))==(case[1]!={}) and art.Male_2 and not is_new(art.Male_2,art.get("kit")),case[0]+": chân dung")
		if case[1]:
			check(not art.kit.made.keys().any(func(key): return str(key).begins_with("ky-nang")),"giải nén icon khi chưa ai dùng")
		else:
			check(art.keys()==old_art().keys(),"không có gói mà bảng hình bị đổi")
		for i in 3:
			var code:String = TILES.keys()[i]
			var found := {"tra":Kit.skill(art,TILES[code]),"phím tắt":ui.hotkeys.skill_icon({"icon":TILES[code]}),
				"chi tiết":ui.item_details.item_icon({"skill":true,"icon":code},TILES,art)}
			var button := Button.new()
			ui.auto_panel.textures = art
			ui.auto_panel.fill(button,{"icon":TILES[code],"title":""})
			found["tự đánh"] = button.icon
			button.free()
			var strip := Strip.new()
			root.add_child(strip)
			var row := {"icon":TILES[code],"timer":"","id":1}
			strip.refresh([row],{},0,Vector2(1280,720))
			check(strip.slots[0].picture.texture==null,"chưa có hình")
			strip.refresh([row],art,0,Vector2(1280,720))
			found["hiệu ứng"] = strip.slots[0].picture.texture
			strip.free()
			for place in found:
				var picture:Texture2D = found[place]
				check(picture!=null and is_new(picture,art.get("kit"))==case[2][i],"%s, %s, %s"%[case[0],place,code])
				if picture is AtlasTexture:
					check(picture.region==Kit.tile(TILES[code]),"%s, %s: sai ô hình cũ"%[case[0],place])
		check(Kit.skill(art,[])==null and Kit.skill({},TILES.buff)==null,"kỹ năng không có hình")
		# Chưa học thì xám, khóa thì tắt nút; hình mới không được bỏ hai trạng thái này.
		ui.skill_tree.configure(art,TILES)
		var rows := ["708-1","709-1","khong-co"].map(func(code): return {"icon":code,"learned":code=="708-1","name":"Chiêu","short":"","bonus":0,
			"display":"1","buttons":true,"more":code=="708-1","less":false})
		ui.skill_tree.display({"names":["Nhánh"],"rows":rows,"selected":0,"remaining":1,"changed":false})
		var cells:Array = ui.skill_tree.cells
		check(is_new(cells[0].icon.icon,art.get("kit"))==case[2][0] and is_new(cells[1].icon.icon,art.get("kit"))==case[2][1],case[0]+": cây kỹ năng")
		check(cells[2].icon.icon==null and cells[2].icon.text=="?",case[0]+": kỹ năng không có hình")
		check(cells[0].icon.modulate==Color.WHITE and cells[1].icon.modulate==Color("797979"),case[0]+": chưa học phải xám")
		check(not cells[0].more.disabled and cells[1].more.disabled,case[0]+": nút cộng bị khóa")
		ui.free()

# Icon trang bị và vật phẩm: đủ gói, thiếu món, hỏng món, thiếu gói, ở mọi chỗ vẽ. Hình rơi dưới đất giữ nguyên.
const WARES := {"Icon/EquipIcon1.unity3d/kiem":[1.0,1.0,1.0,60.0,30.0],"Icon/EquipIcon1.unity3d/da":[1.0,62.0,1.0,40.0,40.0],
	"Icon/EquipIcon2.unity3d/hoicham":[2.0,1.0,1.0,50.0,50.0],"Resources/Item/MapSprite.unity3d/MapSprite/kiem":[1.0,124.0,1.0,40.0,40.0]}

func check_goods():
	check(Kit.GOODS.all(func(group): return group in Pack.EXTRAS),"gói icon vật phẩm phải được tải")
	for case in [["đủ gói",fresh("trang-bi",["kiem"]).merged(fresh("vat-pham",["da"])),[true,true,false,false]],
			["thiếu món",fresh("trang-bi",["kiem"]),[true,false,false,false]],["thiếu gói",{},[false,false,false,false]]]:
		var art := {}
		for sheet in ["items1","items2"]:
			art[sheet] = ImageTexture.create_from_image(solid(Color.BLUE,Vector2i(256,64)))
		var ui = preload("res://src/ui/view.gd").new()
		root.add_child(ui)
		ui.open(art,{},case[1],{},false,WARES)
		check(not art.has("kit") or art.kit.shelf.is_empty(),"giải nén icon vật phẩm khi chưa ai dùng")
		for i in WARES.size():
			var code:String = WARES.keys()[i]
			var box:Array = WARES[code]
			var cell := preload("res://src/ui/item_box.gd").new()
			cell.display({"id":1,"icon":box,"name":"Món"},art,false)
			var button := Button.new()
			ui.auto_panel.textures = art
			ui.auto_panel.fill(button,{"icon":box,"title":""})
			var goods := preload("res://src/ui/welfare_slots.gd").entries("1,2",{"1":{"Name":"Món","IconBundleDir":code.get_base_dir(),"Icon":code.get_file()}},WARES,art)
			var found := {"ô vật phẩm":cell.icon,"tự đánh":button.icon,"phúc lợi":goods[0].icon,"kệ hàng":preload("res://src/ui/token_shelf.gd").atlas(box,art),
				"món vừa nhận":Hint.image(box,art),"chi tiết":ui.item_details.item_icon({"icon":code},WARES,art)}
			cell.free()
			button.free()
			for place in found:
				var picture:Texture2D = found[place]
				check(picture!=null and (picture is ImageTexture)==case[2][i],"icon vật phẩm: %s, %s, %s"%[case[0],place,code])
				check(maxf(picture.get_width(),picture.get_height())==maxf(box[3],box[4]),"icon vật phẩm: %s, %s lệch cỡ"%[case[0],place])
				if picture is AtlasTexture:
					check(picture.region==Rect2(box[1],box[2],box[3],box[4]) and picture.atlas==art["items%d"%int(box[0])],"icon vật phẩm: %s, %s sai ô hình cũ"%[case[0],place])
		check(ui.item_details.item_icon({"icon":"khong-co"},{"Icon/EquipIcon1.unity3d/hoicham":WARES.values()[2]},art) is AtlasTexture,"món không có icon phải về dấu hỏi")
		ui.free()
	check(Kit.item({},[1,1,1,10,10])==null and Kit.item({},[])==null,"vật phẩm không có hình")
	check_shelf()

# Biểu cảm: đúng số cũ, thiếu món thì hình cũ, chưa ai xem thì chưa giải nén.
func check_stickers():
	check(Kit.STICKERS in Pack.EXTRAS,"gói biểu cảm phải được tải")
	for whole in [true,false]:
		var kit := Kit.new(fresh("bieu-cam",range(148).filter(func(i): return i!=7).map(func(i): return "bc_%d"%i)) if whole else {})
		var ui = preload("res://src/ui/chat.gd").new()
		root.add_child(ui)
		ui.set_stickers(ImageTexture.create_from_image(solid(Color.BLUE,Vector2i(512,320))),kit)
		ui.open()
		check(ui.stickers.item_count==148 and kit.made.is_empty(),"biểu cảm chưa ai xem mà đã giải nén")
		var inline:Array = ui.lines.spans("a<sprite=3>b<sprite=7><sprite=148>")
		check(inline.size()==4 and inline[1][0]==(kit.made["bieu-cam/bc_3"] if whole else ui.lines.icons[3]) and inline[3][0]==ui.lines.icons[7],"biểu cảm trong dòng chat")
		check(kit.made.size()==int(whole),"dòng chat giải nén nhiều hơn số biểu cảm có trong tin")
		for kind in [5,9]:
			ui.append({1:"Lam",2:"",3:"đi thôi<sprite=3>",4:kind})
		await process_frame
		var written:Array = [ui.special]+ui.preview.rows.filter(func(output): return output.icons)
		check(written.size()>1 and written.all(func(output): return output.faces==kit),"dòng chat nhỏ và dòng đặc biệt dùng hình khác khung chat")
		ui.stickers.show()
		for i in 148:
			var picture:Texture2D = ui.stickers.get_item_icon(i)
			check((picture is ImageTexture)==(whole and i!=7),"bảng chọn biểu cảm số %d"%i)
			if whole and i!=7:
				check(picture==kit.made["bieu-cam/bc_%d"%i],"bảng chọn sai biểu cảm số %d"%i)
		ui.stickers.item_clicked.emit(30,Vector2.ZERO,MOUSE_BUTTON_LEFT)
		check(ui.draft.text=="#30","mã biểu cảm gửi lên server bị đổi")
		kit.settle(kit.waiting.map(func(job): return job.key))
		ui.free()

# Hình to được thu về vừa đủ nét, chỉ giữ một số icon, và món hỏng ruột thì về hình cũ.
func check_shelf():
	var names := range(Kit.SHELF+5).map(func(i): return "mon%d"%i)
	var wares := {}
	var files := {}
	var sizes := {}
	var picture := solid(Color.RED,Vector2i(160,80)).save_webp_to_buffer()
	for i in names.size():
		wares["Icon/a/"+names[i]] = [1,i,0,40,40]
		sizes[names[i]] = {"rong":160,"cao":80}
		files[names[i]+".webp"] = picture
	var cut:PackedByteArray = solid(Color.BLUE,Vector2i(160,80)).save_webp_to_buffer()
	for i in range(26,cut.size()):
		cut[i] = 0xff
	files["mon0.webp"] = cut
	files["ui.json"] = JSON.stringify({"schema":Pack.SCHEMA,"mon":sizes}).to_utf8_buffer()
	var kit := Kit.new(Pack.read({"vat-pham":pack("vat-pham",files)}))
	var art := {"items1":ImageTexture.create_from_image(solid(Color.BLUE,Vector2i(512,64)))}
	kit.install(art,{},wares)
	var first := Kit.item(art,[1,0,0,40,40])
	var second := Kit.item(art,[1.0,1.0,0.0,40.0,40.0])
	check(second.get_size()==Vector2(40,20) and Kit.item(art,[1,1,0,40,40])==second,"icon giữ cạnh dài của hình cũ và chỉ tạo một lần")
	var jobs := kit.waiting.duplicate()
	kit.settle(jobs.map(func(job): return job.key))
	check(jobs[1].image.get_size()==Vector2i(60,30) and jobs[1].image.has_mipmaps(),"icon phải thu về vừa đủ nét")
	check(jobs[0].image.get_size()==Vector2i(40,40) and jobs[0].image.get_pixel(5,5).b>0.9 and first.get_size()==Vector2(40,20),"món hỏng ruột phải về hình cũ")
	for i in names.size():
		Kit.item(art,[1,i,0,40,40])
	check(kit.shelf.size()==Kit.SHELF and Kit.item(art,[1,1,0,40,40])!=second,"giữ quá nhiều icon vật phẩm")
	kit.settle(kit.waiting.map(func(job): return job.key))

const SOCIAL := ChatPlan.Window_.ART+MailPlan.Window_.ART+FriendPlan.Window_.ART+QuestPlan.Window_.ART+Team.ART+People.ART+Nearby.ART+Inspection.ART+Advert.ART+Family.ART+Guild.ART

# Đủ mọi món các bảng nhân vật, kỹ năng, rèn đúc và xã hội cần, trừ món missing.
func whole(missing:="") -> Dictionary:
	var groups := {}
	for key in Role.ART+Points.ART+Picker.ART+Tree_.ART+Hotkeys.ART+Crafting.ART+Crystals.ART+Signet.ART+(MARKET.values()+EVENTS.values()+RARE.values()+[Query.ART,Kit.SERIES.values(),["chung/tien_do_khung","chung/tien_do_ruot"]]).reduce(func(all,part): return all+part,[])+WelfareFrame.ART+SOCIAL:
		if key!=missing:
			groups.get_or_add(key.get_slice("/",0),{})[key.get_slice("/",1)] = true
	var paths := {"font":pack("font",letters())}
	var bytes := solid(Color("557766")).save_webp_to_buffer()
	for group in groups:
		var files := {}
		var sizes := {}
		for name in groups[group]:
			files[name+".webp"] = bytes
			sizes[name] = {"rong":64,"cao":64,"lat":[16,16,16,16]}
		files["ui.json"] = JSON.stringify({"schema":Pack.SCHEMA,"mon":sizes}).to_utf8_buffer()
		paths[group] = pack(group,files)
	return Pack.read(paths)

# Mở lần lượt từng bảng, trả về [tên, bảng có dùng bộ hình không, vùng bấm].
func tour(kit:Dictionary) -> Array:
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.open({},{"role_info":RolePlan.plan(),"role_points":PointsPlan.plan()},kit)
	ui.startup.hide()
	ui.cover.hide()
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Sample"})
	ui.hud.hide()
	ui.layout(Vector2(root.size))
	var found := []
	var note := func(name:String,node:Control,used:bool):
		for i in 3:
			await process_frame
		found.append([name,used,areas(node)])
		node.hide()
	ui.profile.panel.show()
	await note.call("nhân vật",ui.profile.panel,ui.profile.window.kit!=null)
	ui.profile.panel.show()
	ui.profile.allocation.show()
	await note.call("tiềm năng",ui.profile.allocation,ui.profile.allocation.window.kit!=null)
	ui.profile.picker.open()
	await note.call("chân dung",ui.profile.picker,ui.profile.picker.kit!=null)
	var skills := range(5).map(func(i): return {"icon":"","learned":i<3,"name":"Chiêu %d"%i,"short":"","bonus":0,"display":"1","buttons":true,"more":i==0,"less":false})
	ui.skill_tree.display({"names":["Chung","Nhánh"],"rows":skills,"selected":0,"remaining":1,"changed":false})
	await note.call("kỹ năng",ui.skill_tree.panel,ui.skill_tree.kit!=null)
	var choices := range(5).map(func(i): return {"id":i+1,"name":"Chiêu","icon":[]})
	ui.hotkeys.open({"slots":[choices[0],{},choices[1],{},{},choices[2]],"groups":[choices,choices,[]]})
	ui.hotkeys.show_group(0)
	await note.call("phím tắt",ui.hotkeys,ui.hotkeys.kit!=null)
	ui.crafting.panel.show()
	await note.call("chế tạo",ui.crafting.panel,ui.crafting.kit!=null)
	for mode in [0,-1,-2,Crystals.REFINE]:
		ui.crystals.display({"mode":mode,"owner":9,"enabled":mode==0,"capacity":36,"slots":{},"products":[],"fee":"0","bound":false,"bag":{},"keys":[]},{},true)
		await note.call("huyền tinh %d"%mode,ui.crystals,ui.crystals.kit!=null)
	for part in [ui.enhance,ui.signet]:
		part.show()
		await note.call(part.get_script().resource_path.get_file(),part,part.kit!=null)
	ui.free()
	return found

# Như tour() cho các bảng mua bán, kho, thiết lập và tự đánh. Mỗi bảng có đủ hàng để mọi nút của nó hiện ra.
func market(kit:Dictionary) -> Array:
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.open({},{"token_shop":TokenPlan.plan()},kit)
	ui.startup.hide()
	ui.cover.hide()
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Sample"})
	ui.hud.hide()
	ui.layout(Vector2(root.size))
	var found := []
	var note := func(name:String,node:Control,used:bool):
		for i in 3:
			await process_frame
		found.append([name,used,areas(node)])
	var stock := goods()
	for i in stock.slots:
		stock.slots[i].merge({"db":i+1,"locked":false,"amount":1,"price":5,"money":"5 bạc","cost":"5 bạc"})
	ui.warehouse.display({"open":true,"owner":9,"hand_label":"999 Vạn 9999","store_label":"0","bag":stock,"store":stock},{},"")
	await note.call("thương khố",ui.warehouse,ui.warehouse.kit!=null)
	ui.warehouse.hide()
	ui.trade.display({"open":true,"available":5,"ticket":1,"name":"B","confirmed":true,"other":true,"fixed":false,"ready":true,"full":false,
		"labels":["1","2","3"],"bag":stock,"mine":{"capacity":10,"slots":stock.slots},"theirs":{"capacity":10,"slots":{}}},{})
	await note.call("giao dịch",ui.trade,ui.trade.kit!=null)
	ui.trade.hide()
	var rows:Array = stock.slots.values().slice(0,4)
	ui.stalls.display({"mode":"sell","title":"Tiệm","listed":rows,"items":rows},{},20)
	await note.call("bày bán",ui.stalls,ui.stalls.kit!=null)
	ui.stalls.show_review(rows[1],4)
	await note.call("đặt giá",ui.stalls,ui.stalls.kit!=null)
	ui.stalls.clear_review()
	ui.stalls.toggle.pressed.emit()
	check(ui.stalls.minimized and (not ui.stalls.kit or not ui.stalls.ground.visible),"ẩn cửa hàng thì ẩn cả khung")
	ui.stalls.hide()
	ui.shop.set_inventory({"slots":stock.slots,"capacity":60,"buyback":rows,"cards":{}},{})
	ui.shop.artwork({"shop":ImageTexture.create_from_image(solid(Color.WHITE,Vector2i(2288,1002)))})   # chưa có tấm hình này thì tab cũ rộng theo chữ
	ui.shop.display(Store_.view({"open":true,"tab":{1:"Tiệm",2:7,3:range(9).map(func(i): return {1:i+1,2:900,3:0,4:1,5:0,6:0,7:0,8:0,9:43200,10:0,11:0,12:153,13:3 if i==1 else -1,14:5}),4:1,5:75,6:"",7:"",8:[]}},
		{"900":{"Name":"Hồn Thạch","Price":10}},[0,99999,0,0]))
	await note.call("tiệm mua",ui.shop,ui.shop.kit!=null)
	ui.shop.select(1)
	await note.call("hộp mua",ui.shop,ui.shop.kit!=null)
	ui.shop.select(-1)
	ui.shop.switch_to(1)
	await note.call("tiệm bán",ui.shop,ui.shop.kit!=null)
	ui.shop.hide()
	ui.level_up.show()
	await note.call("luyện hóa",ui.level_up,ui.level_up.kit!=null)
	ui.level_up.hide()
	ui.settings.show_shortcuts(true,true,true)
	ui.settings.open([80,45,300,1,0,0,1,0,1,0,0,1,1,0,2])
	await note.call("thiết lập",ui.settings.panel,ui.settings.kit!=null)
	ui.settings.panel.hide()
	var saved := {1:{11:[],12:-1,13:-1},2:{},3:{4:[]},4:[]}
	for field in ui.auto_panel.fields:
		saved[field[0]][field[1]] = 1
	ui.auto_panel.open(saved)
	await note.call("tự đánh",ui.auto_panel.panel,ui.auto_panel.kit!=null)
	ui.auto_panel.panel.hide()
	ui.quick_items.picker.open("Chọn",[{"name":"Thuốc","icon":[]},{"name":"Rượu","icon":[]}],{})
	await note.call("ô nhanh",ui.quick_items.picker,ui.quick_items.picker.kit!=null)
	ui.quick_items.picker.hide()
	ui.tokens.open(TokenPlan.catalog(TokenPlan.Driver.new()))
	await note.call("kỳ trân các",ui.tokens.panel,ui.tokens.window.kit!=null)
	ui.tokens.change(3)
	await note.call("gói nạp",ui.tokens.panel,ui.tokens.window.kit!=null)
	ui.tokens.change(1)
	ui.tokens.select(0)
	await note.call("hộp mua đồng",ui.tokens.order,ui.tokens.kit!=null)
	ui.free()
	return found

const SCHOOLS := {"1":{"Name":"Thiếu Lâm","Elemental":1},"2":{"Name":"Thiên Vương","Elemental":1}}
const LONG := "Tên Dài Nhất Có Thể"

# Như tour(), cho các bảng xã hội, có dữ liệu mẫu để dựng dòng.
func social(kit:Dictionary) -> Array:
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.open({},{"chat_box":ChatPlan.plan(),"mail_box":MailPlan.plan(),"friend_box":FriendPlan.plan(),"quest_book":QuestPlan.plan()},kit)
	ui.startup.hide()
	ui.cover.hide()
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Sample"})
	ui.hud.hide()
	ui.layout(Vector2(root.size))
	var found := []
	var note := func(name:String,node:Control,used:bool):
		for i in 3:
			await process_frame
		found.append([name,used,areas(node)])
	for part in [["tán gẫu",ui.chat],["hộp thư",ui.mail],["hảo hữu",ui.friends],["nhiệm vụ",ui.book]]:
		part[1].show()
		part[1].panel.show()
		await note.call(part[0],part[1].window,part[1].window.kit!=null)
		part[1].hide()
	var data := {"id":1,"leader":9,"members":{9:{"name":"Sample","level":60,"map":1,"x":0,"y":0,"hp":1,"max_hp":2,"portrait":1,"faction":1},
		10:{"name":LONG,"level":61,"map":1,"x":0,"y":0,"hp":1,"max_hp":2,"portrait":1,"faction":2}},"requests":{11:{"name":LONG,"level":9,"faction":1,"portrait":1}},"invite":{},"tip":""}
	ui.team.me = 9
	ui.team.receive(data,SCHOOLS)
	ui.team.open()
	for i in 2:
		ui.team.select_tab(i)
		await note.call("tổ đội %d"%i,ui.team.panel,ui.team.kit!=null)
	ui.team.panel.hide()
	var people = ui.people
	var stranger := {2:4001,3:LONG,5:1,7:60,8:390,9:170,22:-1,24:1,25:1,30:0,35:0,36:"Thiên Hạ",38:0,39:"Tống Gia",40:0,41:0}
	people.factions = SCHOOLS
	people.me = 9
	people.choose("search",{})
	people.receive(50065,{1:[stranger]})
	await note.call("tìm người",people.panel,people.kit!=null)
	people.details(stranger)
	await note.call("lệnh người chơi",people.panel,people.kit!=null)
	people.close_commands()
	people.choose("rank",{})
	await note.call("xếp hạng",people.panel,people.kit!=null)
	people.panel.hide()
	ui.nearby.panel.show()
	ui.nearby.display({"near":[{"slot":0,"id":4000,"name":LONG,"kind":"enemy","school":"Thiếu Lâm","element":1,"level":90}]})
	await note.call("ở gần",ui.nearby.panel,ui.nearby.kit!=null)
	ui.nearby.panel.hide()
	ui.inspection.show()
	await note.call("xem trang bị",ui.inspection,ui.inspection.kit!=null)
	ui.inspection.hide()
	ui.bag.show()
	ui.bag.advertisement.show()
	await note.call("quảng bá",ui.bag.advertisement,ui.bag.advertisement.kit!=null)
	ui.bag.hide()
	var family = ui.family
	family.receive({"mode":"create"},SCHOOLS)
	await note.call("tạo gia tộc",family.panel,family.kit!=null)
	family.dismiss()
	family.receive({"mode":"list","member":false,"rows":[{1:1,2:"Tống",3:LONG,4:1,5:"Tuyển người",7:20,8:"Thiên Hạ"}]},SCHOOLS)
	await note.call("danh sách gia tộc",family.panel,family.kit!=null)
	family.dismiss()
	family.receive({"mode":"roster","role":9,"rank":1,"data":{1:20,2:"Tống",4:1,5:"Đồng lòng. ".repeat(40),6:"",7:range(12).map(func(i): return {1:9+i,2:LONG,3:1,4:int(i==0),5:99,7:1}),
		9:[{2:3000,3:LONG,4:1,6:60,7:3,8:639000000000000000}],10:5,11:1}},SCHOOLS)
	family.select(2)
	await note.call("gia tộc",family.panel,family.kit!=null)
	family.choose("ranks")
	await note.call("bổ nhiệm",family.panel,family.kit!=null)
	family.choose("notice")
	await note.call("tôn chỉ",family.panel,family.kit!=null)
	family.choose("requests")
	await note.call("đơn xin",family.panel,family.kit!=null)
	var styles := {}
	for row in family.rows.buttons:
		styles[row.get_theme_stylebox("normal")] = true
	check(family.kit==null or styles.size()==1,"mỗi dòng gia tộc một StyleBox")
	family.dismiss()
	var guild = ui.guild
	guild.receive({"create":true},SCHOOLS)
	await note.call("tạo bang",guild.panel,guild.kit!=null)
	guild.receive({"info":{2:"Thiên Hạ",3:4,4:120,5:2,6:9,7:1,8:60,9:5,10:2,11:"Đồng tâm hiệp lực. ".repeat(9),12:LONG},"rank":1,"family_rank":1,"silver":3,7:"1",9:"5",10:"2"},SCHOOLS)
	await note.call("bang hội",guild.panel,guild.kit!=null)
	for key in ["slogan","donate"]:
		guild.edit(key)
		await note.call("bang hội "+key,guild.panel,guild.kit!=null)
		guild.prompt.hide()
	guild.receive({"members":{1:[{1:1,2:"Tống",3:20,4:3}],2:range(12).map(func(i): return {1:9+i,2:LONG,3:1,4:mini(i,4),5:99,9:"Tống",11:1}),3:1,4:3},"rank":1,"me":9},SCHOOLS)
	guild.list.select(3)
	await note.call("thành viên bang",guild.panel,guild.kit!=null)
	guild.list.hide()
	for board in [{"mode":"shares","rows":[{1:1,8:LONG,4:"Tống",9:1,7:0.1}],"data":{}},{"mode":"vote","rows":[{1:1,2:LONG,3:1,5:99,9:"Tống",13:3,14:1}],"data":{1:52,2:"21/12",3:"27/12",4:""}}]:
		guild.receive({"board":board.merged({"page":1,"total":3})},SCHOOLS)
		await note.call("bang hội "+board.mode,guild.panel,guild.kit!=null)
	guild.board.hide()
	guild.child("land")
	guild.receive({"land":{"rows":[{2:1,3:"Thạch Cổ Trấn",5:3,6:1,8:1}],"total":1,"edit":true}},SCHOOLS)
	guild.land.select(0)
	await note.call("lãnh thổ",guild.panel,guild.kit!=null)
	ui.free()
	return found

func check_social():
	var before := await social({})
	for case in [["",[]],["xa-hoi/gia_huy",["gia tộc","tạo gia tộc","danh sách gia tộc","bổ nhiệm","tôn chỉ","đơn xin","tạo bang","bang hội","bang hội slogan","bang hội donate",
			"thành viên bang","bang hội shares","bang hội vote","lãnh thổ"]],["hud/bang_muc",["ở gần"]]]:
		var found := await social(whole(case[0]))
		for i in before.size():
			check(not before[i][1] and found[i][1]!=(before[i][0] in case[1]),"%s: thiếu '%s'"%[before[i][0],case[0]])
			check(before[i][2]==found[i][2] and before[i][2].size()>0,"%s: thiếu '%s' thì vùng bấm đổi"%[before[i][0],case[0]])
			if before[i][2]!=found[i][2]:
				print(before[i][0]," ",before[i][2].size()," nút, có bộ hình thì ",found[i][2].size())
				for j in mini(before[i][2].size(),found[i][2].size()):
					if before[i][2][j]!=found[i][2][j]:
						print(before[i][0]," ",before[i][2][j]," -> ",found[i][2][j])

# Từng bảng: đủ món thì đổi, thiếu một món thì cả bảng giữ cũ, lúc nào vùng bấm cũng như cũ.
func check_windows():
	root.size = Vector2i(1600,900)
	var before := await tour({})
	var after := await tour(whole())
	for i in before.size():
		check(not before[i][1] and after[i][1],"%s: chưa đổi sang bộ hình"%before[i][0])
		check(before[i][2]==after[i][2] and before[i][2].size()>1,"%s: vùng bấm đổi"%before[i][0])
	for case in [["nhan-vat/tb_mu",["nhân vật"]],["chung/o_nhap",["tiềm năng","chế tạo"]],["hud/vong_ky_nang",["kỹ năng","phím tắt"]],
			["chung/khung_hop_thoai",["chân dung"]]]:
		var lacking := await tour(whole(case[0]))
		for i in before.size():
			check(lacking[i][1]!=(before[i][0] in case[1]),"%s: thiếu %s"%[before[i][0],case[0]])
			check(before[i][2]==lacking[i][2],"%s: thiếu %s thì vùng bấm đổi"%[before[i][0],case[0]])

func check_market():
	for extent in [Vector2i(1280,800),Vector2i(1600,720)]:
		root.size = extent
		var before := await market({})
		var after := await market(whole())
		check(before.map(func(row): return row[0])==MARKET.keys(),"thiếu bảng: %s"%[before.map(func(row): return row[0])])
		for i in before.size():
			check(not before[i][1] and after[i][1],"%s: chưa đổi sang bộ hình"%before[i][0])
			check(before[i][2]==after[i][2] and before[i][2].size()>1,"%s: vùng bấm đổi %s"%[before[i][0],after[i][2].filter(func(area): return area not in before[i][2])])
	for piece in ["chung/o_nhap","chung/khung_hop_thoai","chung/tab_ngang","hoat-dong/the_hang","hoat-dong/thoat_game","nhan-vat/lo_luyen"]:
		for row in await market(whole(piece)):
			check(row[1]!=(piece in MARKET[row[0]]),"%s: thiếu %s"%[row[0],piece])

# Như market() cho hoạt động, xếp hạng, Chúc Phúc, Bản Đồ và Phúc Lợi. Phúc Lợi cần bố cục thật của prefab nên máy không có gói thì bỏ qua.
func events(kit:Dictionary) -> Array:
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	var plans := MapPlan.new()
	var gifts := Fixture.real("welfare")
	ui.open({},{"local_map":plans.plan(),"welfare":gifts},kit)
	ui.startup.hide()
	ui.cover.hide()
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Sample"})
	ui.hud.hide()
	ui.layout(Vector2(root.size))
	var found := []
	var note := func(name:String,node:Control,used:bool):
		for i in 3:
			await process_frame
		found.append([name,used,areas(node)])
	var goods := range(3).map(func(i): return {"id":i+1,"name":"Món","count":2,"source":{2:i+1}})
	ui.agenda.show_day({"day":6,"level":50,"entries":range(8).map(func(i): return {"id":i,"map":1,"npc":2,"name":"Chiến Trường Tống Kim","time":"20:00","level":40+5*i,"state":i%4,"rewards":goods})})
	await note.call("hoạt động",ui.agenda.panel,ui.agenda.kit!=null)
	ui.agenda.panel.hide()
	var prizes := range(28).map(func(i): return {"id":i+1,"name":"Món","count":1,"qty":5,"effect":i%8-1,"color":Color.YELLOW,"source":{2:i+1}})
	ui.draw_panel.display({"rows":prizes,"index":3,"running":false,"begin":true,"claim":true,"choices":true,"history":prizes.slice(0,3)},true)
	await note.call("quay sò",ui.draw_panel,ui.draw_panel.kit!=null)
	ui.draw_panel.hide()
	ui.people.factions = {"1":{"Name":"Thiếu Lâm","Elemental":1},"2":{"Name":"Cái Bang","Elemental":4}}
	ui.people.choose("rank",{})
	ui.people.show_ranking({1:range(11).map(func(i): return {8:i+1,3:"Tên Dài Nhất Có Thể",6:150,4:1+i%2,7:2147483647}),2:0,3:97})
	ui.people.ranks.select(-1)
	await note.call("xếp hạng",ui.people.panel,ui.people.kit!=null)
	ui.people.panel.hide()
	ui.people.choose("search",{})
	var players := range(4).map(func(i): return {2:i+50,3:"Tên Dài Nhất Có Thể",5:1+i%2,7:99,22:-1,36:"Thiên Hạ"})
	ui.people.receive(50065,{1:players})
	await note.call("tìm người",ui.people.panel,ui.people.kit!=null)
	ui.people.details(players[1])
	await note.call("người chơi",ui.people.panel,ui.people.kit!=null)
	ui.people.names = {"6":{"Name":"Phượng Tường"}}
	ui.people.receive(50066,players[1].merged({8:20,9:30,24:6,39:"Gia"}))
	await note.call("vị trí",ui.people.panel,ui.people.kit!=null)
	ui.people.panel.hide()
	ui.board.chart.receive(50064,{1:range(9).map(func(i): return {1:i+1,2:"Tên Dài Nhất Có Thể",3:99,4:1,5:2,6:3400,7:5,8:"Tống"}),2:1,3:2})
	await note.call("xếp hạng sự kiện",ui.board.chart,ui.board.chart.kit!=null)
	ui.board.chart.reset()
	ui.prayer.display({"action":0,"left":2,"start":true,"claim":true},{"history":"<color=#29b4ff>Thủy</color>","word":"Lời giải. ".repeat(9),"thing":"Việc","buffs":"Phúc","awards":[]})   # ô thưởng trôi theo độ dài lời giải
	for index in 5:                                          # kim phải chỉ vào giữa hình đang sáng
		ui.prayer.point(index*72+36,index+1)
		if ui.prayer.kit:
			var toward:Vector2 = ui.prayer.signs[index].position+ui.prayer.signs[index].size/2-ui.prayer.CENTER
			check(absf(angle_difference(toward.angle()+PI/2,deg_to_rad(ui.prayer.arrow.rotation_degrees)))<0.01,"kim chúc phúc lệch ô %d"%index)
	await note.call("chúc phúc",ui.prayer.panel,ui.prayer.kit!=null)
	ui.prayer.panel.hide()
	plans.start(ui.local_map)
	ui.local_map.quick.column.get_child(0).button_pressed = true
	await note.call("bản đồ",ui.local_map,ui.local_map.window.kit!=null)
	ui.local_map.choose_tab(1)
	ui.local_map.show_world(ui.local_map.revision,plans.atlas(),{"all":plans.art(600,600)})
	await note.call("thế giới",ui.local_map,ui.local_map.window.kit!=null)
	ui.local_map.choose_tab(2)
	ui.local_map.world_map.populate([{1:1,2:"Thiên Hạ",3:1,4:"#ffe050",5:1,6:5}])
	ui.local_map.world_map.select_at(ui.local_map.world_map.project(Vector2(600,600)))
	await note.call("lãnh thổ",ui.local_map,ui.local_map.window.kit!=null)
	ui.local_map.dismiss()
	plans.free()
	if gifts:
		var driver := preload("res://src/infra/network/welfare_tabs.gd").new()
		var data := Capture.welfare_packets([37,37,37,37,37,37,37,37])
		var sheets := {"recharge":ImageTexture.create_from_image(solid(Color.WHITE,Vector2i(1024,1000)))}   # chưa có tấm hình này thì mục nạp cũ thiếu biểu ngữ
		ui.welfare.open_window(false,sheets)
		for code in data:
			ui.welfare.choose(code)
			driver.request({"action":"open","kind":code},9)
			driver.receive(code,Capture.Proto.encode(data[code][0],data[code][1]),12,[],100)
			ui.welfare.receive(driver.snapshot(100),{"37":{"Name":"Food"}},{},sheets)
			await note.call("phúc lợi %d"%code,ui.welfare.panel,ui.welfare.window.kit!=null)
		ui.welfare.choose(637)
		for activity in ui.welfare.bonus_pages:
			ui.welfare.open_bonus(activity)
			await note.call("mục nạp %d"%activity,ui.welfare.panel,ui.welfare.window.kit!=null)
	ui.free()
	return found

func check_events():
	for extent in [Vector2i(1280,800),Vector2i(1600,720)]:
		root.size = extent
		var before := await events({})
		var after := await events(whole())
		check(before.map(func(row): return row[0]).slice(0,EVENTS.size())==EVENTS.keys(),"thiếu bảng: %s"%[before.map(func(row): return row[0])])
		for i in before.size():
			check(not before[i][1] and after[i][1],"%s: chưa đổi sang bộ hình"%before[i][0])
			check(before[i][2]==after[i][2] and before[i][2].size()>1,"%s: vùng bấm đổi %s"%[before[i][0],after[i][2].filter(func(area): return area not in before[i][2])])
	for piece in ["chung/dong_ds","hoat-dong/hang_1","hoat-dong/banh_xe","hoat-dong/bd_di_bo","hoat-dong/phao_hoa","hoat-dong/bieu_ngu","chung/tab_ngang"]:
		for row in await events(whole(piece)):
			check(row[1]!=(piece in EVENTS.get(row[0],WelfareFrame.ART)),"%s: thiếu %s"%[row[0],piece])

# Các bảng ít gặp và những thứ dùng chung còn lại của Godot.
func rare(kit:Dictionary) -> Array:
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	var textures := {"Elemental_Iron_Medium":ImageTexture.create_from_image(solid(Color.RED)),"Elemental_Iron_Small":ImageTexture.create_from_image(solid(Color.RED))}
	var old := textures.duplicate()
	ui.open(textures,{},kit)
	ui.startup.hide()
	ui.cover.hide()
	ui.layout(Vector2(root.size))
	check((textures.Elemental_Iron_Medium!=old.Elemental_Iron_Medium)==(Kit.new(kit).image("nhan-vat/he_kim")!=null) and textures.Elemental_Iron_Small==old.Elemental_Iron_Small,"huy hiệu hệ")
	var found := []
	var note := func(name:String,node:Control,used:bool):
		for i in 3:
			await process_frame
		found.append([name,used,areas(node)])
	ui.shells.show()
	ui.shells.display({"bet":10,"rates":{},"enabled":[true,true,true,true],"pos":4,"storage":9,"owned":7,"stage":2,"reward":"Nhận","stages":["Một","Hai","Ba"],"history":["[color=yellow]Một[/color]"]},true)
	check(ui.shells.highlights[4].modulate.a==1 and ui.shells.borders[2].visible and not ui.shells.borders[1].visible,"vỏ sò: ô và mức đang sáng")
	await note.call("vỏ sò",ui.shells,ui.shells.kit!=null)
	ui.shells.panel.hide()
	var items := {"1":{"Name":"Món","IsEquip":true},"2":{"Name":"Món"}}
	ui.rounds.display({"step":0,"rows":[[1,1],[2,5]]},items,{},{},{},"<color=yellow>Lời</color> dẫn")
	ui.rounds.display({"step":1,"row":[2,5],"coins":20,"remove":true},items)
	await note.call("du long các",ui.rounds,ui.rounds.kit!=null)
	ui.rounds.hide()
	var goods := {0:{"id":1,"name":"Món","count":2,"source":{1:1,2:1}}}
	for gear in [true,false]:
		ui.submission.display({"title":"<color=red>Nộp</color> đồ","message":"Lời","detail":"Tỉ lệ","include_gear":gear,"capacity":20,"bag":goods,"placed":goods.merged({-1:goods[0]} if gear else {})},true)
	await note.call("nộp vật phẩm",ui.submission,ui.submission.kit!=null)
	ui.submission.hide()
	ui.submission.display({})
	await note.call("giftcode",ui.submission,ui.submission.kit!=null)
	ui.submission.hide()
	ui.resource_bonus.receive({1:true,2:[{1:1,2:1},{1:2,2:3}]},[{"name":"a.zip","size":1000}],items)
	await note.call("quà tải",ui.resource_bonus,ui.resource_bonus.kit!=null)
	ui.resource_bonus.dismiss()
	ui.challenge.present({1:solid(Color.BLUE).save_png_to_buffer(),2:["1","2","3"]})
	await note.call("kiểm tra bot",ui.challenge,ui.challenge.kit!=null)
	ui.challenge.dismiss()
	ui.query_progress.present(1,"Đang tải")
	var ring:TextureRect = ui.query_progress.ring
	check((ring!=null)==(Kit.new(kit).ready(Query.ART)) and (not ring or ring.get_rect().size==ui.query_progress.spinner.size),"vòng chờ dữ liệu")
	ui.query_progress.clear()
	var sheet := Admin.new({})
	root.add_child(sheet)
	sheet.dress(Kit.new(kit))
	sheet.layout(Vector2(root.size))
	sheet.populate([["AddMoney <loại>","Thêm tiền"]])
	sheet.show()
	await note.call("lệnh gm",sheet,sheet.kit!=null)
	sheet.free()
	if Kit.new(kit).ready(["chung/cuon_nen","chung/cuon_num"]):
		var grey := ui.find_children("*","Button",true,false).filter(func(node): return node.flat and not node.has_theme_stylebox_override("pressed"))
		check(grey.is_empty(),"nút chỉ có hình còn nháy ô xám: %s"%[grey])
	ui.free()
	return found

func check_rare():
	for extent in [Vector2i(1280,800),Vector2i(1600,720)]:
		root.size = extent
		var before := await rare({})
		var after := await rare(whole())
		check(before.map(func(row): return row[0])==RARE.keys(),"thiếu bảng: %s"%[before.map(func(row): return row[0])])
		for i in before.size():
			check(not before[i][1] and after[i][1],"%s: chưa đổi sang bộ hình"%before[i][0])
			check(before[i][2]==after[i][2] and before[i][2].size()>1,"%s: vùng bấm đổi %s"%[before[i][0],after[i][2].filter(func(area): return area not in before[i][2])])
	for piece in ["chung/nut_phu","chung/khung_noi_dung","hoat-dong/vo_so","chung/khung_hop_thoai","hud/can_num"]:
		for row in await rare(whole(piece)):
			check(row[1]!=(piece in RARE[row[0]]),"%s: thiếu %s"%[row[0],piece])

# Màn chính: gói giả có đủ món, bớt một món missing.
func main_art(missing:="",extra:=[]) -> Dictionary:
	var view = preload("res://src/ui/view.gd").new()
	var names := {"chung":{},"hud":{},"hoat-dong":{},"vao-game":{}}
	for key in HudDress.art(view)+Guide.ART+EntryDress.ART+Cover.ART+extra:
		if key!=missing:
			names[key.get_slice("/",0)][key.get_slice("/",1)] = true
	view.free()
	var result := Pack.read({"font":pack("font",letters())})
	for group in names:
		result.merge(fresh(group,names[group].keys()))
	return result

const SCREEN := {"margin":0.0,"title":"Sample","town":"Thạch Cổ Trấn","hero":Vector2.ZERO,"trial":{"actors":0,"window":0},"armed":false,"striking":false,
	"portrait":"Male_1","stick":{"center":Vector2(170,630),"diameter":160.0,"alpha":1.0,"offset":Vector2.ZERO,"handle":80.0},
	"vitals":{"level":120,"values":[130,0,210,7],"limits":[350,101,500,10]},"bar":[{},{"id":1,"icon":TILES["708-1"],"timer":{"duration":10.0,"left":4.0}}],
	"aura":{"active":true,"id":2,"icon":TILES["709-1"]},"effects":[{"icon":TILES.buff,"timer":"1:00","id":1}]}

func main_screen(kit:Dictionary) -> CanvasLayer:
	var ui = window(kit)
	var look := old_art()
	for key in ["Avarta_Class","Background_Level","Joytick","Joytick_Click"]:
		look[key] = look.Male_1
		if not ui.hud.kit:
			ui.hud.textures[key] = look.Male_1
	ui.hud.textures.merge(look)
	ui.hud.show()
	ui.layout(Vector2(root.size))
	var person := {"name":"Một","level":9,"map":6,"x":0,"y":0,"hp":3,"max_hp":9,"portrait":1,"faction":1,"sex":0,"outfit":{},"forge":0,"series":0}
	ui.team.mini.apply({"id":1,"leader":9,"members":{9:person,10:person}},9,{},{},{})
	ui.team.mini.tab.button_pressed = true
	ui.nearby.target.display(4,{4:{1:4,2:"Người",4:3,5:118,16:2,17:9,24:1}},{},{},{},{},ui.hud.textures,true,true)
	ui.draw_state(SCREEN.duplicate(true))
	return ui

# Server gửi tên Tinh Anh màu #001eff, Thủ Lĩnh #e100ff: đọc được trên biển mực của khung mục tiêu mà vẫn khác nhau (KiemTheMobile#419).
func check_target_names(face):
	var hues := []
	for name in ["<color=#001eff>Tinh Anh - Gấu</color>","<color=#e100ff>Thủ Lĩnh - Gấu</color>","Gấu"]:
		var id := 5000+hues.size()
		face.display(id,{id:{1:id,2:name,4:1,5:15,9:5,10:10}},{},{},id*1000,true,true)
		var tint:Color = face.title.get_theme_color("font_color")
		check(Kit.contrast(tint,Kit.SLATE)>=Kit.CONTRAST,"tên mục tiêu khó đọc: %s %s"%[name,tint])
		check(hues.all(func(other): return absf(other-tint.h)>0.1),"tên mục tiêu trùng màu: "+name)
		hues.append(tint.h)
	face.clear()

func check_main_screen():
	for extent in [Vector2i(1280,800),Vector2i(1600,720)]:
		root.size = extent
		var views := [main_screen({}),main_screen(main_art())]
		for menu in [false,true]:
			for ui in views:
				ui.bottom.select(menu,true)
				ui.profile.modes.visible = menu
				ui.draw_state(SCREEN.duplicate(true))
				for id in ui.board.BUTTONS:
					ui.board.accept(50063,{1:id,2:1})
				ui.board.accept(50061,{1:"Tống Kim",2:"TIME|60",3:["Hạng 1","Hạng 2"]})
				ui.board.accept(50062,{1:1234})
				for now in [0,2000]:
					ui.stall_labels.update_rows([{"id":2,"leader":false,"mounted":false,"point":Vector2(extent)/2}],{2:"Thu Mua Huyền Tinh Các"},"",1.0,1,now)
			await process_frame
			await process_frame
			var found := []
			for ui in views:
				check(ui.profile.fold.visible==(ui.hud.kit!=null),"nút thu gọn nhân vật chỉ có khi đủ bộ hình mới")
				ui.profile.fold.hide()                       # nút của riêng bộ mới (KiemTheMobile#429)
				found.append(areas(ui.layers)+[ui.hud.skill_bar.cells])
			check(found[0]==found[1] and found[0].size()>20,"vùng bấm màn chính đổi ở cỡ %s, menu %s"%[extent,menu])
		var sign:Button = views[1].stall_labels.active[2].sign
		check(sign.get_theme_font("font").get_string_size(sign.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sign.get_theme_font_size("font_size")).x<=sign.size.x,"tên cửa hàng dài bị cắt")
		check(views[1].board.streak.fallback.text=="1234" and views[1].board.streak.fallback.size.x<=190,"số liên trảm tràn khỏi nền")
		check(views[0].hud.kit==null and views[1].hud.kit!=null and views[1].caption.guide!=null,"đủ món thì cả màn đổi")
		var ui = views[1]
		check(is_new(ui.auto_panel.launch.icon,ui.hud.kit) and is_new(ui.mount.icon,ui.hud.kit) and is_new(ui.menu_skins.bag.picture,ui.hud.kit) and ui.menu_skins.bag.background==null,"nút và menu dùng hình mới")
		ui.bottom.set_locked(true)
		var held:Color = ui.bottom.lock_move.self_modulate
		ui.bottom.set_locked(false)
		check(held!=ui.bottom.lock_move.self_modulate,"khóa di chuyển phải nhìn ra")
		var tints := []
		for mode in [5,6]:
			ui.profile.update_mode(mode,0,ui.hud.textures)
			tints.append(ui.profile.mode.self_modulate)
		check(tints[0]!=tints[1],"chế độ PK dùng chung hình phải khác màu")
		ui.caption.display(Vector2(extent),null,true,false)
		check(ui.caption.guide.visible and not ui.caption.path.visible,"Tự tìm đường")
		ui.caption.display(Vector2(extent),null,true,true)
		check(ui.caption.duel.visible and not ui.caption.fight.visible and not ui.caption.duel.get_rect().grow(-1).intersects(ui.caption.guide.get_rect().grow(-1)),"Tự động đánh")
		ui.caption.display(Vector2(extent),null,false,false)
		check(not ui.caption.guide.visible,"hết tự đi thì tắt")
		check_target_names(ui.monster_face)
		for view in views:
			view.free()
	for missing in ["hud/bang_muc","hud/pk_server","chung/khung_menu"]:
		var ui = main_screen(main_art(missing))
		check(HudDress.parts(ui).all(func(piece): return piece.get("kit")==null) and ui.bottom.kit==null,"thiếu %s mà còn mảnh đổi hình"%missing)
		check(not ui.hud.textures.has("Btn_gan"),"thiếu %s mà bảng hình bị đổi"%missing)
		ui.free()
	var ui = main_screen(main_art("hoat-dong/tu_tim_duong"))
	check(ui.hud.kit!=null and ui.caption.guide==null,"thiếu hình tự tìm đường thì chỉ giữ chữ cũ")
	ui.free()

const ROSTER := [{"name":"Một","level":180,"faction":1,"sex":0,"assigned":true},{"name":"Hai","level":35,"faction":2,"sex":1,"assigned":true}]

# Các màn trước khi vào game, mở lần lượt trên cả hai kiểu.
const SERVERS := {"phase":"servers","role":0,"name":"","enabled":true,"recent":2,"servers":[{"title":"Máy chủ đề cử","rows":[]},
	{"title":"Cụm 1 - 10","rows":[{"id":1,"status":"Tốt","name":"Một","message":"Mở"},{"id":2,"status":"Bảo trì","name":"Hai","message":"Mở"}]}]}

func entry_steps() -> Dictionary:
	var session := func(ui,phase:String): ui.show_session({"phase":phase,"role":0,"name":"","enabled":true,"choices":ROSTER,"options":[{"id":1,"label":"Thôn"}]})
	return {"đăng nhập":func(ui): session.call(ui,"guest"),"đăng ký":func(ui): ui.access.open("register"),
		"quên mật khẩu":func(ui): ui.access.open("recover"),"mã email":func(ui): ui.access.render({"page":"email","address":"a","seconds":9}),
		"chọn nhân vật":func(ui):
			ui.access.cancel()
			session.call(ui,"roster"),
		"tạo nhân vật":func(ui): session.call(ui,"creation"),
		"máy chủ vừa chơi":func(ui): ui.show_session(SERVERS),
		"chọn máy chủ":func(ui): ui.servers.show_group(1)}

func entry(kit:Dictionary) -> CanvasLayer:
	var ui = window(kit)
	var skins := {}
	for part in ["scene","logo","back","slot","picked","exit","enter","male","male_on","female","female_on","name","create"]:
		skins[part] = ImageTexture.create_from_image(solid(Color.BLUE))
	ui.form.set_roster_art({"skins":skins})
	# Hình cũ đủ cỡ thì nút quay lại không có chữ, đúng như client thật.
	ui.servers.decorate(ImageTexture.create_from_image(Image.create(1024,816,false,Image.FORMAT_RGBA8)))
	ui.form.offer_remember(true)
	return ui

# Ba thẻ này có bố cục riêng khi đủ bộ hình (#433): đủ nút, nút nào cũng nằm trọn trong màn và không đè nhau.
func check_card(found:Array,step:String,screen:Rect2,least:int):
	found = found.filter(func(row): return row[0]!="ScrollContainer")
	check(found.size()==least,"màn %s có %d chỗ bấm, cần %d"%[step,found.size(),least])
	for i in found.size():
		var area := Rect2(found[i][1],found[i][2])
		check(screen.encloses(area),"màn %s, cỡ %s: %s ra ngoài màn"%[step,screen.size,found[i]])
		for j in i:
			var other := Rect2(found[j][1],found[j][2])
			# Con mắt nằm trong ô mật khẩu của nó.
			check(not area.intersects(other) or area.encloses(other) or other.encloses(area),"màn %s, cỡ %s: %s đè %s"%[step,screen.size,found[i],found[j]])

# Con mắt: hiện rồi che lại, không cho xem mật khẩu máy đã nhớ, và thiếu hình thì không có.
func check_eye():
	var ui = entry(main_art("",EntryDress.EYES))
	var field:LineEdit = ui.form.form.password
	var eye:Button = field.get_meta("eye")
	field.text = "abc"
	eye.pressed.emit()
	check(not field.secret,"bấm con mắt phải hiện mật khẩu")
	eye.pressed.emit()
	check(field.secret,"bấm lần nữa phải che lại")
	eye.pressed.emit()
	ui.form.prefill("a","da-nho")
	check(field.secret and field.text=="da-nho" and not eye.visible,"mật khẩu máy đã nhớ không được cho xem")
	field.text_changed.emit("da-nh")
	check(not eye.visible,"xóa một chữ vẫn chưa được cho xem")
	field.text_changed.emit("")
	check(eye.visible,"xóa hết thì có lại con mắt")
	ui.free()
	ui = entry(main_art())
	check(not ui.form.form.password.has_meta("eye"),"gói cũ chưa có hình thì không có con mắt")
	ui.free()

# Nút chưa có chức năng: đủ hình thì hiện, bấm thì báo rồi tự tắt, không sinh thao tác nào. Thiếu một hình thì ẩn cả nhóm.
func check_offers():
	for extent in [Vector2i(1280,800),Vector2i(1600,720)]:
		root.size = extent
		var ui = entry(main_art("",EntryDress.FRAME+EntryDress.EYES+EntryDress.SOCIAL+EntryDress.SIDE))
		entry_steps()["đăng nhập"].call(ui)
		ui.layout(Vector2(extent))
		await process_frame
		check_card(areas(ui.form)+areas(ui.access),"đăng nhập đủ nút",Rect2(Vector2.ZERO,extent),15)
		var offers = ui.form.form.login.find_children("*","Control",true,false).filter(func(node): return node.has_method("tell"))[0]
		ui.form.drain()
		var presses:Array = offers.get_children().filter(func(node): return node is Button)
		for press in presses:
			press.pressed.emit()
			check(offers.note.visible and press.accessibility_name in offers.note.text,"bấm %s phải báo sắp có"%press.accessibility_name)
		check(presses.size()==7 and ui.form.drain().is_empty(),"nút chưa có chức năng không được sinh thao tác")
		offers._process(2.1)
		check(not offers.note.visible,"câu báo phải tự tắt")
		ui.show_session({"phase":"authenticating","role":0,"name":"","enabled":true})
		var locked:Array = presses+ui.access.links.get_children()
		check(ui.access.is_visible_in_tree() and locked.all(func(node): return node.disabled),"đang đăng nhập thì hai thẻ vẫn hiện, mọi nút khóa")
		ui.show_session({"phase":"guest","role":0,"name":"","enabled":true})
		check(locked.all(func(node): return not node.disabled),"đăng nhập lỗi thì bấm lại được")
		ui.free()
	var ui = entry(main_art("vao-game/dn_apple",EntryDress.SOCIAL+EntryDress.SIDE))
	check(ui.form.theme.has_icon("thoi_ho_tro",ui.form.form.Ink.KIND) and not ui.form.theme.has_icon("dn_google",ui.form.form.Ink.KIND),"thiếu một hình thì ẩn đúng nhóm đó")
	ui.free()

# Chạm hoặc bấm chuột thật vào giữa một nút, đi qua đủ đường xử lý của Godot và của client.
func finger(node:Control,touch:bool):
	var point:Vector2 = root.get_final_transform()*(node.get_global_transform_with_canvas()*(node.size/2))
	for down in [true,false]:
		var event = InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
		event.position = point
		event.pressed = down
		if not touch:
			event.global_position = point
			event.button_index = MOUSE_BUTTON_LEFT
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		await process_frame

# Một cú chạm chỉ được làm một việc: dấu × từng vừa hỏi xóa vừa đăng nhập, vì nút trong vùng cuộn cho chạm đi tiếp (swipe_scroll.gd).
func check_quick_tap(ui):
	for touch in [true,false]:
		var how := "chạm" if touch else "chuột"
		ui.drain()
		await finger(ui.quick.lines["nguoichoi0"],touch)
		check(ui.drain().map(func(row): return row.op)==["login_saved"],how+" vào dòng thì đăng nhập đúng một lần")
		await finger(ui.quick.bins["nguoichoi2"],touch)
		check(ui.drain().is_empty() and ui.client_dialog.visible,how+" vào dấu × thì chỉ hỏi lại, không đăng nhập")
		await finger(ui.client_dialog.accept,touch)
		check(ui.drain().map(func(row): return [row.op,row.user])==[["forget_account","nguoichoi2"]] and not ui.client_dialog.visible,how+" Đồng ý thì xóa đúng tài khoản")

# Thẻ Tài khoản nhanh qua chính các cửa của ui: bấm, chờ, lỗi, thiếu mật khẩu, thêm và xóa.
func check_quick():
	var ops := func(list): return list.map(func(row): return [row.op,row.get("user","")])
	for extent in [Vector2i(1280,800),Vector2i(1600,720),Vector2i(1104,920)]:
		root.size = extent
		var ui = entry(main_art("",EntryDress.FRAME+EntryDress.SIDE))
		var guest := {"phase":"guest","role":0,"name":"","enabled":true}
		var quick = ui.quick
		ui.show_session(guest)
		ui.layout(Vector2(extent))
		check(not quick.visible,"máy không nhớ được tài khoản thì không có thẻ nhanh")
		ui.remembers = true
		check(quick.last({"user":"a","server":"S1","name":"Kiếm","level":9})=="S1" and quick.last({"user":"a","name":"Kiếm","level":9})=="Kiếm · Cấp 9"
			and quick.last({"user":"a","server":"","name":""})=="Chưa vào game","dòng lần chơi gần nhất, kể cả khi chỉ có một máy chủ")
		var rows := []
		for i in 7:
			rows.append({"user":"nguoichoi%d"%i,"ready":i!=1,"server":"S1 - Biên Kinh Phủ","sex":i%2})
		ui.show_session(guest)
		quick.show_accounts(rows,{})
		ui.layout(Vector2(extent))
		await process_frame
		var found := areas(quick).filter(func(row): return row[0]!="ScrollContainer")
		var window:Rect2 = quick.scroll.get_global_rect()
		check(quick.is_visible_in_tree() and found.size()==15,"thẻ nhanh có %d chỗ bấm, cần 15"%found.size())
		check(Rect2(Vector2.ZERO,extent).encloses(quick.frame.get_global_rect()),"thẻ nhanh ra ngoài màn ở cỡ %s"%extent)
		check(not quick.more.get_global_rect().intersects(window) and window.size.y>0,"nút thêm tài khoản đè danh sách")
		var paper:Rect2 = ui.form.form.user.get_global_rect()
		check(not quick.frame.get_global_rect().intersects(paper),"thẻ nhanh đè ô nhập")
		ui.drain()
		quick.lines["nguoichoi0"].pressed.emit()
		check(ops.call(ui.drain())==[["login_saved","nguoichoi0"]] and quick.waiting=="","bấm một dòng thì chỉ sinh một lần đăng nhập")
		ui.show_session(guest.merged({"phase":"authenticating"},true))
		ui.layout(Vector2(extent))
		check(quick.is_visible_in_tree() and quick.waiting=="nguoichoi0" and quick.more.disabled and quick.lines.values().all(func(line): return line.disabled),"đang đăng nhập thì có vòng chờ và khóa mọi dòng")
		check(quick.lines["nguoichoi0"].modulate.a==1 and quick.lines["nguoichoi2"].modulate.a<1,"chỉ dòng đang chờ còn rõ")
		ui.show_session(guest)
		check(quick.waiting=="" and not quick.more.disabled and quick.lines.values().all(func(line): return not line.disabled),"lỗi thì tắt vòng chờ, bấm lại được")
		quick.lines["nguoichoi1"].pressed.emit()
		check(ui.drain().is_empty() and ui.form.form.user.text=="nguoichoi1" and ui.form.form.password.text=="","thiếu mật khẩu thì điền tên, chưa đăng nhập")
		quick.more.pressed.emit()
		check(ui.drain().is_empty() and ui.form.form.user.text=="","thêm tài khoản thì ô để trống")
		quick.bins["nguoichoi2"].pressed.emit()
		check(ui.drain().is_empty() and ui.client_dialog.visible,"xóa phải hỏi lại")
		var typed := func(): return [ui.form.form.user.text,ui.form.form.password.text]
		ui.form.prefill("nguoichoi2","bimat")
		ui.client_dialog.reply(false)
		check(ui.drain().is_empty() and typed.call()==["nguoichoi2","bimat"],"không đồng ý thì không xóa, ô nhập giữ nguyên")
		for held in ["nguoichoi2","nguoichoi3"]:
			ui.form.prefill(held,"bimat")
			quick.bins["nguoichoi2"].pressed.emit()
			ui.drain()
			ui.client_dialog.reply(true)
			check(ops.call(ui.drain())==[["forget_account","nguoichoi2"]],"đồng ý thì xóa đúng tài khoản")
			check(typed.call()==(["",""] if held=="nguoichoi2" else [held,"bimat"]),"xóa nguoichoi2 lúc ô nhập có %s mà còn %s"%[held,typed.call()])
		await check_quick_tap(ui)
		ui.access.open("register")
		ui.layout(Vector2(extent))
		check(not quick.visible,"trang Đăng ký không có thẻ nhanh")
		ui.free()

func check_entry():
	await check_quick()
	check_eye()
	await check_offers()
	for extent in [Vector2i(1280,800),Vector2i(1600,720)]:
		root.size = extent
		var views := [entry({}),entry(main_art())]
		check(views[0].form.theme==null and views[1].form.theme!=null and views[1].cover.kit!=null,"đủ món thì các màn vào game đổi")
		# Tên bản đồ dài nhất trong dữ liệu, ở cả hai thứ tự: báo tên trước hoặc xếp chỗ trước.
		var cover:Control = views[1].cover
		for town in ["Đấu trường môn phái (Thiên Vương)","Vân Trung Trấn","Đông Long Hổ Huyễn Cảnh"]:
			cover.report({"name":town})
			for view in [Vector2(1280,800),Vector2(1600,720)]:
				cover.layout(view)
				var label:Label = cover.title
				var width:float = label.get_theme_font("font").get_string_size(town,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
				var side:float = label.position.x-cover.plaque.position.x
				check(width<=label.size.x and side>10 and is_equal_approx(cover.plaque.end.x-label.get_rect().end.x,side),"tên bản đồ chạm mép biển ở màn tải: "+town)
		cover.report({})
		var steps := entry_steps()
		for step in steps:
			var found := []
			for ui in views:
				if step=="tạo nhân vật":
					ui.form.set_roster_art({"skins":ui.form.form.skins})
				steps[step].call(ui)
				ui.layout(Vector2(extent))
			await process_frame
			await process_frame
			for ui in views:
				# Thẻ đăng nhập nằm ẩn dưới màn mã email và có bố cục riêng (#433).
				found.append((areas(ui.form) if step!="mã email" else [])+areas(ui.access)+areas(ui.servers))
			if step in ["đăng nhập","đăng ký","quên mật khẩu"]:
				check_card(areas(views[1].form if step=="đăng nhập" else views[1].access)+(areas(views[1].access) if step=="đăng nhập" else []),step,Rect2(Vector2.ZERO,extent),{"đăng nhập":7,"đăng ký":8,"quên mật khẩu":5}[step])
				continue
			check(found[0]==found[1] and found[0].size()>1,"vùng bấm đổi ở màn %s, cỡ %s"%[step,extent])
		for ui in views:
			ui.free()
	for missing in ["vao-game/the_nv_moi","chung/tab_doc","hud/vong_dang_chon"]:
		var ui = entry(main_art(missing))
		check(ui.form.theme==null and ui.access.theme==null and ui.access.paper==null and ui.servers.theme==null and ui.login_scene.texture==null,"thiếu %s mà còn màn đổi hình"%missing)
		ui.free()

# Mở app thật: màn đăng nhập mặc ngay, các bảng khác làm dần, xong thì HUD vẫn ẩn.
func check_pacing():
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.open({},{},main_art().merged(full()),{},true)
	check(ui.form.theme!=null and ui.servers.theme!=null and ui.message_box.kit!=null and ui.hud.kit==null and ui.fitting.size()>30,"màn đăng nhập phải xong trước")
	ui.show_session({"phase":"guest","role":0,"enabled":true})
	var turns := 0
	while ui.fitting:
		ui.fit()
		turns += 1
	check(turns>1 and ui.hud.kit!=null and ui.message_box.kit!=null and not ui.hud.is_visible_in_tree(),"mặc dần %d lượt"%turns)
	ui.free()

# Màn mở đầu dùng hình nằm sẵn trong app, nên máy trắng cũng có.
func check_opening():
	var images := Pack.new().opening()
	check(images.keys()==["nen_tai","logo","tien_do_khung","tien_do_ruot"],"hình của màn mở đầu")
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.first_screen.present(images)
	ui.startup.dress(images)
	ui.layout(Vector2(1280,800))
	check(ui.first_screen.visible and ui.first_screen.ink and ui.first_screen.backdrop.texture==null,"màn mở đầu dùng hình mới")
	ui.show_update_status({"phase":"loading world","progress":{"files":3,"complete":0,"file":"world.zip","total":9216,"done":1024,"percent":11,"speed":512},"version":"2","app":1,"reason":""})
	check(not ui.first_screen.visible and ui.startup.visible and ui.startup.bars.size()==2,"màn tải dùng hình mới")
	for line in ui.startup.lines:
		check(line.get_theme_color("font_color").get_luminance()<0.3,"chữ trên tranh sáng phải là chữ mực: "+line.text)
	ui.free()

# Ruột thanh: đầy bao nhiêu cũng giữ cỡ của hai đầu, chỉ cắt bớt.
func check_gauge():
	var kit := Kit.new(main_art())
	var bar := ProgressBar.new()
	bar.size = Vector2(300,30)
	bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	kit.gauge(bar,"hud/thanh_khung","hud/ruot_mau")
	var fill = bar.get_theme_stylebox("fill")
	check(fill.full==bar.size.x and fill.flipped and bar.get_theme_stylebox("background").full==0,"thanh máu cắt theo bề ngang")
	# Ruột đổ kín lòng của từng khung, tới tận hai mũi, ở mọi mức và cả hai chiều (KiemTheMobile#425).
	for frame in Kit.HOLLOWS:
		var hollow:Array = Kit.HOLLOWS[frame]
		for mode in [ProgressBar.FILL_BEGIN_TO_END,ProgressBar.FILL_END_TO_BEGIN]:
			bar.fill_mode = mode
			kit.gauge(bar,frame,"hud/ruot_mau")
			fill = bar.get_theme_stylebox("fill")
			var whole:Array = fill.columns(Rect2(Vector2.ZERO,bar.size))
			check(whole.size()==hollow.size()*2 and is_equal_approx(whole[0].x+whole[-1].x,bar.size.x),"%s: ruột đầy phải tới cả hai mũi"%frame)
			for i in hollow.size():
				check(is_equal_approx(whole[i].y,hollow[i][1]*bar.size.y) and is_equal_approx(whole[i].z,hollow[i][2]*bar.size.y),"%s: ruột lệch viền lòng ở cột %d"%[frame,i])
			for level in [0.03,0.5,0.9]:
				var part:Array = fill.columns(Rect2(0,0,bar.size.x*level,bar.size.y))
				check(absf(part[-1].x-part[0].x-(whole[-1].x-whole[0].x)*level)<0.1 and (part[-1]==whole[-1] if fill.flipped else part[0]==whole[0]),"%s: mức %s sai"%[frame,level])
	# Mức không đổi thì dùng lại lưới, đổi thì dựng lại.
	var paper := RenderingServer.canvas_item_create()
	var kept := []
	for width in [300.0,300.0,150.0]:
		fill.draw(paper,Rect2(0,0,width,30))
		kept.append(fill.cast)
	RenderingServer.free_rid(paper)
	check(is_same(kept[0],kept[1]) and not is_same(kept[1],kept[2]) and kept[2][3]!=kept[0][3],"lưới ruột thanh phải giữ lại khi mức không đổi")
	bar.free()
	var area := kit.around("hud/khung_chan_dung",Vector2(72,80),92)
	check(area.has_point(Vector2(72,80)) and is_equal_approx(area.size.x*0.7,92),"khung tròn ôm vừa đĩa")

func check_packs(folder:String):
	var kit := Kit.new(Pack.read({"font":folder+"/font.zip","chung":folder+"/chung.zip"}))
	check(kit.ready(names().map(func(name): return "chung/"+name)),"gói thật thiếu món")
	check_tight(kit)
	for key in [Kit.TITLE,Kit.TEXT,Kit.SECTION,Kit.VALUE]:
		var lacking := Array((VIETNAMESE+VIETNAMESE.to_upper()).split("")).filter(func(letter): return not kit.font(key).has_char(letter.unicode_at(0)))
		print("FONT_LACKS ",key," ",lacking)
		check(lacking.is_empty(),"font thiếu chữ tiếng Việt")

# Font của từng vai trò, kể cả khi gói thiếu font đó (KiemTheMobile#431).
func check_roles():
	var bytes:PackedByteArray = ThemeDB.fallback_font.data
	for missing in ["","The","TheMuc","TheDam","TheMuc TheDam","The TheMuc TheDam"]:
		var files := letters()
		for name in ["The","TheMuc","TheDam"]:
			if name not in missing.split(" "):
				files["ChiTangBong-%s.ttf"%name] = bytes
		var kit := Kit.new(Pack.read({"font":pack("font",files),"chung":pack("chung",art())}))
		var plain:Font = kit.cut(Kit.TEXT if missing.split(" ")[0]!="The" else Kit.FORMER)
		var strong:Font = kit.cut(Kit.SECTION) if "TheMuc" not in missing else kit.cut(Kit.VALUE)
		var slanted:Font = kit.cut(Kit.VALUE)
		check(plain!=null and kit.font(Kit.TEXT)==plain,"thiếu \"%s\": sai font chữ thường"%missing)
		for row in [["đậm",kit.heavy(Kit.TEXT),strong],["tiêu đề mục",kit.font(Kit.SECTION),strong],["giá trị",kit.font(Kit.VALUE),slanted]]:
			if row[2]:
				check(row[1]==row[2],"thiếu \"%s\": sai font %s"%[missing,row[0]])
			else:                                             # không còn font đậm nào thì tô đậm chữ thường
				check(row[1] is FontVariation and row[1].base_font==plain and row[1].variation_embolden>0,"thiếu \"%s\": %s không có nét đậm"%[missing,row[0]])
		check(kit.font(Kit.TITLE)==kit.cut(Kit.TITLE) and kit.heavy(Kit.TITLE).base_font==kit.cut(Kit.TITLE),"thiếu \"%s\": font tiêu đề đổi theo"%missing)
		var line := RichTextLabel.new()
		kit.write(line,Kit.TEXT,20)
		check(line.get_theme_font("normal_font")==plain and line.get_theme_font("italics_font")==plain and line.get_theme_font("bold_font")==kit.heavy(Kit.TEXT),"thiếu \"%s\": thẻ [b] sai font"%missing)
		line.free()
		# Chữ sáng trên hình: nét đậm, còn gói cũ giữ đúng font cũ.
		var badge := Label.new()
		kit.caption(badge,20)
		check(badge.get_theme_font("font")==(kit.cut(Kit.SECTION) if "TheMuc" not in missing else plain),"thiếu \"%s\": chữ trên hình sai font"%missing)
		badge.free()
		var hits := preload("res://src/ui/hit_labels.gd").new()
		root.add_child(hits)
		hits.dress(kit)
		check(hits.digits.base_font==kit.heavy(Kit.TEXT) and (hits.digits.variation_embolden>0)==(hits.digits.base_font is FontVariation),"thiếu \"%s\": số sát thương sai nét đậm"%missing)
		hits.free()

# Thu chữ thì tăng số đơn vị mỗi cỡ, đỉnh và chân dòng tăng theo nên dòng cao như cũ. Tệp lạ hoặc cụt thì để nguyên.
func check_shrink():
	var source := PackedByteArray()
	source.resize(120)
	var put := func(at:int,digits:String):
		for i in digits.length()/2:
			source[at+i] = digits.substr(i*2,2).hex_to_int()
	put.call(0,"000100000002")
	put.call(12,"head".to_ascii_buffer().hex_encode()+"000000000000002c00000036")
	put.call(28,"hhea".to_ascii_buffer().hex_encode()+"000000000000006400000014")
	put.call(44+18,"03e8")                                    # 1000 đơn vị
	put.call(100+4,"0492fedc")                                # đỉnh 1170, chân -292
	var result := Kit.shrink(source,0.5)
	check(result.slice(62,64).hex_encode()=="07d0" and result.slice(104,108).hex_encode()=="0924fdb8","thu chữ sai: %s %s"%[result.slice(62,64).hex_encode(),result.slice(104,108).hex_encode()])
	var changed := range(source.size()).filter(func(i): return source[i]!=result[i])
	check(changed.all(func(i): return i in [62,63,104,105,106,107]),"thu chữ sửa lan sang chỗ khác: %s"%[changed])
	for broken in [PackedByteArray(),source.slice(0,3),source.slice(0,40),source.slice(0,105),"không phải font, chỉ là chữ".to_utf8_buffer()]:
		check(Kit.shrink(broken,0.5)==broken,"tệp cụt phải giữ nguyên")

# Chữ mới trong các ô chật nhất: không rộng hơn chỗ của nó, không phải thu nhỏ hơn hẳn font cũ, dòng cao như cũ.
func check_tight(kit):
	var fresh:Font = kit.font(Kit.TEXT)
	var former:Font = kit.cut(Kit.FORMER)
	for size in [15,20,23,30,36]:
		for font in [fresh,kit.font(Kit.BRIGHT),kit.font(Kit.VALUE)]:
			check(absf(font.get_height(size)-former.get_height(size))<=1 and absf(font.get_ascent(size)-former.get_ascent(size))<=1,"dòng cỡ %d cao khác font cũ"%size)
	# [chữ, bề ngang ô, cỡ, vai trò]: số món, độ bền, thời hạn trong ô vật phẩm; thời gian hiệu ứng; số trên thanh; một dòng chat nhỏ và nhiệm vụ.
	for row in [["9999",56,20,Kit.BRIGHT],["100%",56,20,Kit.BRIGHT],["151d",56,20,Kit.BRIGHT],["29 ngày",66,23,Kit.BRIGHT],["12:34",66,23,Kit.BRIGHT],
			["1.234.567/5.000.000",300,28,Kit.BRIGHT],["Tst8d72ba3: ai đi Bạch Hổ Đường không?",560,30,Kit.TEXT],["Tiêu diệt Cẩm Y Vệ: 12/30",347,28,Kit.TEXT]]:
		var font:Font = kit.font(row[3])
		var sizes := [font,former].map(func(letters): return Kit.Fit.points(letters,row[0],Vector2(row[1],INF),row[2],8,false))
		check(sizes[0]>=sizes[1]-1,"\"%s\" phải thu còn %d, font cũ %d"%[row[0],sizes[0],sizes[1]])
		var width:float = font.get_string_size(row[0],HORIZONTAL_ALIGNMENT_LEFT,-1,sizes[0]).x
		check(width+Kit.Fit.overhang(font,sizes[0])<=row[1],"\"%s\" tràn ô rộng %d"%[row[0],row[1]])

func run():
	DirAccess.make_dir_recursive_absolute(base)
	pack("font",letters())
	pack("chung",art())
	for group in Pack.EXTRAS:
		fresh(group,["708-1"])
	check_index()
	await check_download()
	await check_areas(Vector2i(1280,800))
	await check_areas(Vector2i(1600,720))
	await check_actions()
	check_screen_art()
	await check_screen_areas(Vector2i(1280,800))
	await check_screen_areas(Vector2i(1600,720))
	await check_notices()
	await check_notice_spot()
	await check_notice_cost()
	check_notice_tick()
	check_gain_rows()
	check_quest_stroke()
	await check_quest_list()
	await check_details()
	check_missing()
	check_replacements()
	check_goods()
	await check_stickers()
	await check_windows()
	await check_market()
	await check_events()
	await check_rare()
	await check_main_screen()
	await check_entry()
	check_opening()
	check_pacing()
	await check_decoding()
	check_gauge()
	await check_social()
	check_tails()
	check_roles()
	check_shrink()
	check_bound_coins()
	check_medals()
	check_leftovers()
	await check_hud_letters()
	check_styles()
	await check_corner()
	check_colors()
	var folder := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--packs="):
			folder = argument.trim_prefix("--packs=")
	if folder:
		check_packs(folder)
	else:
		print("SKIP gói thật: không có --packs")
	for name in ["font.zip","chung.zip","hong.zip"]+Pack.EXTRAS.map(func(group): return group+".zip"):
		DirAccess.remove_absolute(base+"/"+name)
	DirAccess.remove_absolute(base)
	if not failures:
		print("PASS interface kit: tải, thiếu hoặc hỏng gói và món, chân dung, icon kỹ năng, vật phẩm và biểu cảm, bảng nhân vật, rèn đúc và xã hội, vùng bấm, viền phẩm chất, màu chữ")
	quit(mini(failures,1))
