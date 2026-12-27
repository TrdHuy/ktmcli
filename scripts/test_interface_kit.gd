extends SceneTree
# Bộ hình Thủy Mặc: tải gói, đọc hình và font, về giao diện cũ khi thiếu, vùng bấm giữ nguyên, chữ đọc được.
# Hình ở đây tự sinh nên chạy được trong CI. Thêm `-- --packs=<thư mục có chung.zip và font.zip>` để kiểm gói thật.
const Kit = preload("res://src/ui/kit.gd")
const Pack = preload("res://src/infra/content/interface_kit.gd")
const Bag = preload("res://src/ui/bag.gd")
const Box = preload("res://src/ui/message_box.gd")
const VIETNAMESE := "aăâbcdđeêghiklmnoôơpqrstuưvxyàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ0123456789.,:;!?%()[]+-/"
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

	func fetch(url:String,_limit:int,_destination:="",_progress:Dictionary={}) -> Array:
		asked.append(url)
		while held:
			await get_tree().process_frame
		return [index.to_utf8_buffer()] if index is String else ([JSON.stringify(index).to_utf8_buffer()] if index else [])

	func ensure(item:Dictionary,_progress:Dictionary={}) -> bool:
		asked.append(item.name)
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
	return {"schema":1,"packs":{"chung":row("chung"),"hud":row("hud")},"font":row("font")}

func check_index():
	check(Pack.wanted(index()).keys()==["font","chung"],"chỉ lấy font và nhóm đang dùng")
	for bad in [null,[],{},{"schema":2,"packs":index().packs,"font":row("font")},{"schema":1,"packs":[],"font":row("font")},
			{"schema":1,"packs":{},"font":row("font")},{"schema":1,"packs":index().packs},{"schema":"1","packs":3}]:
		check(Pack.wanted(bad)=={},"chỉ mục sai phải bị bỏ: %s"%[bad])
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
	check(update.asked==["http://fixture.invalid/regions/ui.json","font","chung"],"chỉ tải gói cần: %s"%[update.asked])
	check((await update.take_kit(job,0)).keys()==["font","chung"],"đọc được hai gói")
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
	check_index()
	await check_download()
	await check_areas(Vector2i(1280,800))
	await check_areas(Vector2i(1600,720))
	await check_actions()
	check_missing()
	check_colors()
	var folder := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--packs="):
			folder = argument.trim_prefix("--packs=")
	if folder:
		check_packs(folder)
	else:
		print("SKIP gói thật: không có --packs")
	for name in ["font.zip","chung.zip","hong.zip"]:
		DirAccess.remove_absolute(base+"/"+name)
	DirAccess.remove_absolute(base)
	if not failures:
		print("PASS interface kit: tải, thiếu hoặc hỏng gói, vùng bấm, viền phẩm chất, màu chữ")
	quit(mini(failures,1))
