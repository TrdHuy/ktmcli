extends SceneTree
# Bộ hình Thủy Mặc: tải gói, đọc hình và font, về giao diện cũ khi thiếu, vùng bấm giữ nguyên, chữ đọc được.
# Hình ở đây tự sinh nên chạy được trong CI. Thêm `-- --packs=<thư mục có chung.zip và font.zip>` để kiểm gói thật.
const Kit = preload("res://src/ui/kit.gd")
const Pack = preload("res://src/infra/content/interface_kit.gd")
const Bag = preload("res://src/ui/bag.gd")
const Box = preload("res://src/ui/message_box.gd")
const HudDress = preload("res://src/ui/hud_dress.gd")
const Guide = preload("res://src/ui/decoration_text.gd")
const EntryDress = preload("res://src/ui/entry_dress.gd")
const Cover = preload("res://src/ui/loading.gd")
const Strip = preload("res://src/ui/effect_strip.gd")
const VIETNAMESE := "aăâbcdđeêghiklmnoôơpqrstuưvxyàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ0123456789.,:;!?%()[]+-/"
var base := OS.get_temp_dir()+"/ktm-interface-kit-%d"%OS.get_process_id()
var failures := 0

class Store:
	var folder:String
	var kept := PackedByteArray()

	func keep_kit(bytes:PackedByteArray):
		kept = bytes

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
	return {"schema":1,"packs":{"chung":row("chung"),"hud":row("hud"),"chan-dung":row("chan-dung"),"ky-nang":row("ky-nang"),"hoat-dong":row("hoat-dong"),"vao-game":row("vao-game")},"font":row("font")}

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
	check(JSON.parse_string(update.store.kept.get_string_from_utf8())==JSON.parse_string(JSON.stringify(index())),"nhớ chỉ mục cho màn mở đầu lần sau")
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

# Màn chính: gói giả có đủ món, bớt một món missing.
func main_art(missing:="") -> Dictionary:
	var view = preload("res://src/ui/view.gd").new()
	var names := {"chung":{},"hud":{},"hoat-dong":{},"vao-game":{}}
	for key in HudDress.art(view)+Guide.ART+EntryDress.ART+Cover.ART:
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

func check_main_screen():
	for extent in [Vector2i(1280,800),Vector2i(1600,720)]:
		root.size = extent
		var views := [main_screen({}),main_screen(main_art())]
		for menu in [false,true]:
			for ui in views:
				ui.bottom.select(menu,true)
				ui.profile.modes.visible = menu
				ui.draw_state(SCREEN.duplicate(true))
			await process_frame
			await process_frame
			var found := []
			for ui in views:
				found.append(areas(ui.layers)+[ui.hud.skill_bar.cells])
			check(found[0]==found[1] and found[0].size()>20,"vùng bấm màn chính đổi ở cỡ %s, menu %s"%[extent,menu])
		check(views[0].hud.kit==null and views[1].hud.kit!=null and views[1].caption.guide!=null,"đủ món thì cả màn đổi")
		var ui = views[1]
		check(is_new(ui.auto_panel.launch.icon) and is_new(ui.mount.icon) and is_new(ui.menu_skins.bag.picture) and ui.menu_skins.bag.background==null,"nút và menu dùng hình mới")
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
		ui.caption.display(Vector2(extent),null,false,false)
		check(not ui.caption.guide.visible,"hết tự đi thì tắt")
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
func entry_steps() -> Dictionary:
	var session := func(ui,phase:String): ui.show_session({"phase":phase,"role":0,"name":"","enabled":true,"choices":ROSTER,"options":[{"id":1,"label":"Thôn"}]})
	return {"đăng nhập":func(ui): session.call(ui,"guest"),"đăng ký":func(ui): ui.access.open("register"),
		"quên mật khẩu":func(ui): ui.access.open("recover"),"mã email":func(ui): ui.access.render({"page":"email","address":"a","seconds":9}),
		"chọn nhân vật":func(ui):
			ui.access.cancel()
			session.call(ui,"roster"),
		"tạo nhân vật":func(ui): session.call(ui,"creation")}

func entry(kit:Dictionary) -> CanvasLayer:
	var ui = window(kit)
	var skins := {}
	for part in ["scene","logo","back","slot","picked","exit","enter","male","male_on","female","female_on","name","create"]:
		skins[part] = ImageTexture.create_from_image(solid(Color.BLUE))
	ui.form.set_roster_art({"skins":skins})
	ui.form.offer_remember(true)
	return ui

func check_entry():
	for extent in [Vector2i(1280,800),Vector2i(1600,720)]:
		root.size = extent
		var views := [entry({}),entry(main_art())]
		check(views[0].form.theme==null and views[1].form.theme!=null and views[1].cover.kit!=null,"đủ món thì các màn vào game đổi")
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
				found.append(areas(ui.form)+areas(ui.access))
			check(found[0]==found[1] and found[0].size()>1,"vùng bấm đổi ở màn %s, cỡ %s"%[step,extent])
		for ui in views:
			ui.free()
	for missing in ["vao-game/the_nv_moi","chung/tab_doc","hud/vong_dang_chon"]:
		var ui = entry(main_art(missing))
		check(ui.form.theme==null and ui.access.theme==null and ui.access.paper==null and ui.login_scene.texture==null,"thiếu %s mà còn màn đổi hình"%missing)
		ui.free()

class Shelf extends Store:
	var files := {}

	func path(item:Dictionary) -> String:
		return files.get(item.name,"")

# Màn mở đầu chỉ dùng gói đã có trong máy, thiếu hay hỏng một thứ thì dùng màn cũ.
func check_opening():
	var shelf := Shelf.new()
	var fill := func(broken:=""):
		for group in Pack.OPENING:
			fresh(group,Pack.OPENING[group],broken)
			shelf.files[group] = base+"/%s.zip"%group
	fill.call()
	var images := Pack.opening(index(),shelf)
	check(images.keys()==["tien_do_khung","tien_do_ruot","nen_tai","logo"] and images.values().all(is_new),"hình của màn mở đầu")
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	images.merge({"role_intro_first.png":images.logo,"role_intro_logo.png":images.logo})
	ui.first_screen.present(images)
	ui.startup.dress(images)
	check(ui.first_screen.ink and ui.first_screen.backdrop.texture==null and ui.startup.bars.size()==2,"màn mở đầu dùng hình mới")
	ui.free()
	for bad in [null,[],{},{"packs":{"chung":row("chung")}}]:
		check(Pack.opening(bad,shelf)=={},"chỉ mục cũ hỏng: %s"%[bad])
	fill.call("nen_tai")
	check(Pack.opening(index(),shelf)=={},"hình hỏng thì dùng màn cũ")
	shelf.files["vao-game"] = base+"/chua-tai.zip"
	check(Pack.opening(index(),shelf)=={},"chưa tải gói thì dùng màn cũ")

# Ruột thanh: đầy bao nhiêu cũng giữ cỡ của hai đầu, chỉ cắt bớt.
func check_gauge():
	var kit := Kit.new(main_art())
	var bar := ProgressBar.new()
	bar.size = Vector2(300,30)
	bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	kit.gauge(bar,"hud/thanh_khung","hud/ruot_mau")
	var fill = bar.get_theme_stylebox("fill")
	check(fill.full==bar.size.x and fill.flipped and bar.get_theme_stylebox("background").full==0,"thanh máu cắt theo bề ngang")
	bar.free()
	var area := kit.around("hud/khung_chan_dung",Vector2(72,80),92)
	check(area.has_point(Vector2(72,80)) and is_equal_approx(area.size.x*0.7,92),"khung tròn ôm vừa đĩa")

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
	await check_main_screen()
	await check_entry()
	check_opening()
	check_gauge()
	check_colors()
	var folder := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--packs="):
			folder = argument.trim_prefix("--packs=")
	if folder:
		check_packs(folder)
	else:
		print("SKIP gói thật: không có --packs")
	for name in ["font.zip","chung.zip","chan-dung.zip","ky-nang.zip","hong.zip"]:
		DirAccess.remove_absolute(base+"/"+name)
	DirAccess.remove_absolute(base)
	if not failures:
		print("PASS interface kit: tải, thiếu hoặc hỏng gói và món, chân dung, icon kỹ năng, vùng bấm, viền phẩm chất, màu chữ")
	quit(mini(failures,1))
