extends SceneTree
# Bộ hình Thủy Mặc: tải gói, đọc hình và font, về giao diện cũ khi thiếu, vùng bấm giữ nguyên, chữ đọc được.
# Hình ở đây tự sinh nên chạy được trong CI. Thêm `-- --packs=<thư mục có chung.zip và font.zip>` để kiểm gói thật.
const Kit = preload("res://src/ui/kit.gd")
const Pack = preload("res://src/infra/content/interface_kit.gd")
const Bag = preload("res://src/ui/bag.gd")
const Box = preload("res://src/ui/message_box.gd")
const Strip = preload("res://src/ui/effect_strip.gd")
const Role = preload("res://src/ui/role_window.gd")
const Points = preload("res://src/ui/allocation_window.gd")
const Picker = preload("res://src/ui/portrait_picker.gd")
const Tree_ = preload("res://src/ui/skill_tree.gd")
const Hotkeys = preload("res://src/ui/hotkeys.gd")
const Crafting = preload("res://src/ui/crafting.gd")
const Crystals = preload("res://src/ui/crystals.gd")
const Signet = preload("res://src/ui/signet.gd")
const Team = preload("res://src/ui/team.gd")
const People = preload("res://src/ui/people.gd")
const Nearby = preload("res://src/ui/nearby.gd")
const Inspection = preload("res://src/ui/inspection.gd")
const Advert = preload("res://src/ui/advertise_item.gd")
const Family = preload("res://src/ui/family.gd")
const Guild = preload("res://src/ui/guild.gd")
const VIETNAMESE := "aăâbcdđeêghiklmnoôơpqrstuưvxyàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ0123456789.,:;!?%()[]+-/"
const RolePlan = preload("test_role_window.gd")
const PointsPlan = preload("test_allocation_window.gd")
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

func names() -> Array:
	var result := {}
	for key in Bag.ART+Box.ART:
		result[key.get_slice("/",1)] = true
	return result.keys()

func pack(name:String,files:Dictionary) -> String:
	var path := base+"/"+name+".zip"
	var zip := ZIPPacker.new()
	zip.open(path)
	for file in files:
		zip.start_file(file)
		zip.write_file(files[file])
		zip.close_file()
	zip.close()
	return path

func art(missing:="",corrupt:="",schema:=Pack.SCHEMA) -> Dictionary:
	var picture := Image.create_empty(64,48,false,Image.FORMAT_RGBA8)
	picture.fill(Color("557766"))
	var bytes := picture.save_webp_to_buffer()
	var files := {}
	var sizes := {}
	for name in names():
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
	return {"schema":1,"packs":{"chung":row("chung"),"hud":row("hud"),"chan-dung":row("chan-dung"),"ky-nang":row("ky-nang"),"nhan-vat":row("nhan-vat"),"xa-hoi":row("xa-hoi")},"font":row("font")}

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
		check(groups.size()==Pack.EXTRAS.size()+1 and not groups.has(broken),"thiếu %s thì các gói khác vẫn dùng"%broken)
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
		return item.is_visible_in_tree() and (item is BaseButton or item is LineEdit or item is ScrollContainer)
		).map(func(item): return [item.get_class(),item.get_global_rect(),item.mouse_filter])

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

func check_colors():
	for tone in ["ffff00","ffeb04","24c1ff","66daf4","00ff00","47b9ff","0acaff","ffffff","ff2929","ffbf29"]:
		check(Kit.contrast(Kit.shade(Color(tone)))>=Kit.CONTRAST,"màu %s khó đọc trên giấy"%tone)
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

func is_new(picture:Texture2D) -> bool:
	return picture is ImageTexture and picture.get_image().get_pixel(9,9).r>0.9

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
		check(is_new(art.Male_1)==(case[1]!={}) and art.Male_2 and not is_new(art.Male_2),case[0]+": chân dung")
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
			strip.refresh([row],{},0,1280)
			check(strip.slots[0].picture.texture==null,"chưa có hình")
			strip.refresh([row],art,0,1280)
			found["hiệu ứng"] = strip.slots[0].picture.texture
			strip.free()
			for place in found:
				var picture:Texture2D = found[place]
				check(picture!=null and is_new(picture)==case[2][i],"%s, %s, %s"%[case[0],place,code])
				if picture is AtlasTexture:
					check(picture.region==Kit.tile(TILES[code]),"%s, %s: sai ô hình cũ"%[case[0],place])
		check(Kit.skill(art,[])==null and Kit.skill({},TILES.buff)==null,"kỹ năng không có hình")
		# Chưa học thì xám, khóa thì tắt nút; hình mới không được bỏ hai trạng thái này.
		ui.skill_tree.configure(art,TILES)
		var rows := ["708-1","709-1","khong-co"].map(func(code): return {"icon":code,"learned":code=="708-1","name":"Chiêu","short":"","bonus":0,
			"display":"1","buttons":true,"more":code=="708-1","less":false})
		ui.skill_tree.display({"names":["Nhánh"],"rows":rows,"selected":0,"remaining":1,"changed":false})
		var cells:Array = ui.skill_tree.cells
		check(is_new(cells[0].icon.icon)==case[2][0] and is_new(cells[1].icon.icon)==case[2][1],case[0]+": cây kỹ năng")
		check(cells[2].icon.icon==null and cells[2].icon.text=="?",case[0]+": kỹ năng không có hình")
		check(cells[0].icon.modulate==Color.WHITE and cells[1].icon.modulate==Color("797979"),case[0]+": chưa học phải xám")
		check(not cells[0].more.disabled and cells[1].more.disabled,case[0]+": nút cộng bị khóa")
		ui.free()

const SOCIAL := ChatPlan.Window_.ART+MailPlan.Window_.ART+FriendPlan.Window_.ART+QuestPlan.Window_.ART+Team.ART+People.ART+Nearby.ART+Inspection.ART+Advert.ART+Family.ART+Guild.ART

# Đủ mọi món các bảng nhân vật, kỹ năng, rèn đúc và xã hội cần, trừ món missing.
func whole(missing:="") -> Dictionary:
	var groups := {}
	for key in Role.ART+Points.ART+Picker.ART+Tree_.ART+Hotkeys.ART+Crafting.ART+Crystals.ART+Signet.ART+SOCIAL:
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

func check_packs(folder:String):
	var kit := Kit.new(Pack.read({"font":folder+"/font.zip","chung":folder+"/chung.zip"}))
	check(kit.ready(Bag.ART+Box.ART),"gói thật thiếu món")
	for key in [Kit.TITLE,Kit.TEXT]:
		var lacking := Array((VIETNAMESE+VIETNAMESE.to_upper()).split("")).filter(func(letter): return not kit.font(key).has_char(letter.unicode_at(0)))
		print("FONT_LACKS ",key," ",lacking)
		check(lacking.is_empty(),"font thiếu chữ tiếng Việt")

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
	check_missing()
	check_replacements()
	await check_windows()
	await check_social()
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
		print("PASS interface kit: tải, thiếu hoặc hỏng gói và món, chân dung, icon kỹ năng, bảng nhân vật, rèn đúc và xã hội, vùng bấm, viền phẩm chất, màu chữ")
	quit(mini(failures,1))
