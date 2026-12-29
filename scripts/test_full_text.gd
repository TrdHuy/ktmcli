extends SceneTree

# Tên trên HUD và trong bảng phải hiện đủ chữ, kể cả tên dài nhất trong dữ liệu game.
# Ô dùng nhanh trống, dòng tên món trong Hành Trang và hai nút QA cũng được kiểm ở đây.
const Fit = preload("res://src/ui/fit_text.gd")
const TOWNS := ["Thạch Cổ Trấn","Long Môn Thạch Quật","Gia Dụ Quan Chiến-Phượng Tường 1","Đấu trường môn phái (Thiên Vương)"]
const SKILLS := ["Liên Hoàn Đoạt Mệnh Thương","Kim Đỉnh Miên Chưởng - Thức 1","Thâu Long Chuyển Phượng_Bản thân"]
const MONSTERS := ["Bang Chúng Ảnh Hội","Đệ Tử Trục Xuất Tuyết Sơn-Thủ Lĩnh","[75]Man Tăng Bất Giới Hòa Thượng[Hỏa]",
	"Nhóm quái phó bản 4-Triệu hồi (Đại Mạc Cổ Thành)"]

func _initialize():
	verify.call_deferred()

func whole(label:Label) -> bool:
	var wrap := label.autowrap_mode!=TextServer.AUTOWRAP_OFF
	var extent := label.get_theme_font("font").get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,
		label.size.x if wrap else -1.0,label.get_theme_font_size("font_size"))
	return not label.clip_text and extent.x<=label.size.x and extent.y<=label.size.y

func pack(name:String) -> Dictionary:
	var zip := ZIPReader.new()
	if zip.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))!=OK:
		return {}
	var data = JSON.parse_string(zip.read_file(name).get_string_from_utf8())
	zip.close()
	return data if data is Dictionary else {}

func verify():
	towns()
	skills()
	monsters()
	quick_slots()
	bag()
	shortcuts()
	print("PASS full names, empty quick slots, bag line and QA shortcuts")
	quit()

func towns():
	var overlay = preload("res://src/ui/overlay.gd").new()
	var names := TOWNS.duplicate()
	for row in pack("tables.json").get("maps",{}).values():
		names.append(row.get("Name",""))
	var room:Vector2 = overlay.TOWN_ROOM
	for town in names:
		var fitted := Fit.block(overlay.font,town,room,16)
		var extent:Vector2 = overlay.font.get_multiline_string_size(town,HORIZONTAL_ALIGNMENT_LEFT,room.x,fitted.points)
		assert(extent.x<=room.x and extent.y<=room.y and extent.y==fitted.height and fitted.points>10,"town "+town)
	# Biển của bộ Thủy Mặc: mọi dòng nằm lọt trong lòng biển, không mất chữ nào.
	for town in names:
		var fitted := Fit.plaque(overlay.font,town,overlay.PLAQUE[0],overlay.PLAQUE[1],overlay.PLAQUE[2],31)
		var widths:Array = fitted.lines.map(func(line): return overlay.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,fitted.points).x)
		assert(" ".join(fitted.lines).strip_edges()==" ".join(town.split(" ",false)) and fitted.lines.size()<=2 and fitted.points>=7,"plaque "+town)
		assert(widths[0]<=overlay.PLAQUE[0] if widths.size()==1 else widths[0]<=overlay.PLAQUE[1] and widths[1]<=overlay.PLAQUE[2],"plaque width "+town)
	var short := Fit.block(overlay.font,TOWNS[0],room,16)
	assert(short.points==16 and short.height==overlay.font.get_height(16),"short town keeps its size")
	overlay.free()

func skills():
	var tree = preload("res://src/ui/skill_tree.gd").new()
	root.add_child(tree)
	var names := SKILLS.duplicate()
	for row in pack("spells.json").get("skills",{}).values():
		if row.get("FactionID",0)>0:
			names.append(row.Name)
	for name in names:
		tree.build_cell({"icon":"","learned":true,"name":name,"short":"Chủ động tấn công ngoại công","bonus":0},0)
		var labels:Array = tree.grid.get_child(-1).get_children().filter(func(node):return node is Label)
		assert(labels[0].text==name and whole(labels[0]) and whole(labels[1]),"skill "+name)
	tree.free()

func monsters():
	for player in [false,true]:
		var face = preload("res://src/ui/target_face.gd").new()
		root.add_child(face)
		face.setup(player)
		for i in MONSTERS.size():
			face.vitals({2:MONSTERS[i],5:180+i,10:23969,11:23969},10)
			assert(face.title.text==MONSTERS[i] and whole(face.title) and whole(face.level) and whole(face.health),"monster "+MONSTERS[i])
			# The next name must not land on the health bar because the last one stretched the label.
			# Two small lines may use the height that one line of the normal size already takes.
			var tallest:float = face.title.get_theme_font("font").get_height(26 if player else 24)
			assert(face.title.get_line_count()*face.title.get_line_height()<=tallest and face.title.size.y<=tallest,"monster line "+MONSTERS[i])
			assert(face.title.get_rect().end.x<=face.border.position.x+1,"monster badge")
		face.vitals({2:"Hổ",5:5,10:1,11:1},10)
		assert(face.title.get_theme_font_size("font_size")==(26 if player else 24),"short name keeps its size")
		face.free()

func quick_slots():
	var ui = preload("res://src/ui/quick_items.gd").new()
	root.add_child(ui)
	ui.show()
	var image := ImageTexture.create_from_image(Image.create(1200,480,false,Image.FORMAT_RGBA8))
	var art := {"bag_effects":image,"items1":image,"item_fallback":image}
	var empty := {"id":-1,"name":"","icon":[],"count":0,"flash":false,"unbound":false,"usable":false}
	var potion := {"id":80,"name":"Thuốc","icon":[1,0,0,20,20],"count":7,"flash":false,"unbound":true,"usable":true}
	var broken := potion.merged({"icon":[]},true)
	var slot = ui.bar.get_child(0)
	ui.display({"entries":[empty,empty]},art)
	assert(slot.icon==null and slot.text=="" and not slot.disabled and slot.frames==image,"empty slot")
	ui.display({"entries":[potion,empty]},art)
	assert(slot.icon is AtlasTexture and slot.quantity_visible and slot.quantity==7,"assigned slot")
	ui.display({"entries":[broken,empty]},art)
	assert(slot.icon==image,"missing picture keeps the fallback")
	ui.display({"entries":[empty,empty]},art)
	assert(slot.icon==null and not slot.quantity_visible,"cleared slot")
	ui.free()

func bag():
	var ui = preload("res://src/ui/bag.gd").new()
	root.add_child(ui)
	var item := {"id":2,"name":"Dao Trì Đại Hoàn Đơn","source":{2:2},"count":900,"color":Color.WHITE,"icon":[]}
	ui.display({"capacity":18,"used":1,"slots":{0:item}},{})
	ui.act({"action":"use","item":{"index":5}},true)
	assert(ui.selected.text=="Vật phẩm không tồn tại!","bag error")
	ui.grid.get_child(0).pressed.emit()
	assert(ui.events.pop_back().op=="inspect_item" and ui.selected.text=="","bag line")
	ui.free()

func shortcuts():
	var ui = preload("res://src/ui/settings.gd").new()
	root.add_child(ui)
	assert(not ui.qa_shortcuts(false,false) and ui.qa_shortcuts(true,false) and ui.qa_shortcuts(false,true))
	ui.show_shortcuts(true,true,false)
	assert(not ui.leave.visible and not ui.outfit.visible and ui.quit_game.visible,"release build")
	ui.show_shortcuts(true,true,true)
	assert(ui.leave.visible and ui.outfit.visible,"QA build")
	ui.quit_game.pressed.emit()
	assert(ui.events.pop_back()=={"op":"confirm_quit"})
	ui.free()
