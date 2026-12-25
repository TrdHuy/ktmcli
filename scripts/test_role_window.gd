extends SceneTree
# Bảng Nhân Vật trên khung dựng từ prefab. Bố cục ở đây tự viết, chỉ dùng chung tên node với prefab thật.
const Profile = preload("res://src/ui/profile.gd")
const Frame = preload("res://src/ui/role_window.gd")
const Gear = preload("res://src/game/profile_gear.gd")
const Assets = preload("res://libs/gamedata/src/module.gd").Assets
const WHITE := [1.0,1.0,1.0,1.0]
var failures := 0

# Bảng đã nhận bố cục mới ngay khi vào cây, để chạy lại các bài test hành vi của bảng cũ.
class Dressed extends "res://src/ui/profile.gd":
	static var plan := {}
	func _ready():
		super()
		dress(plan)

func _initialize():
	run.call_deferred()

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR role window: "+label)

func words(name:String,box:Array) -> Dictionary:
	return {"name":name,"rect":box,"text":{"value":"mẫu","size":20.0,"color":[0,1,0,1],"align":["left","middle"],"wrap":false,"overflow":"show"}}

func picture(name:String,box:Array,extra:={}) -> Dictionary:
	return {"name":name,"rect":box,"image":{"sprite":"a/off","color":WHITE}}.merged(extra)

# Thêm node vào cây theo đường dẫn, tự tạo các node cha còn thiếu.
func put(tree:Dictionary,path:String,node:Dictionary):
	var parent := tree
	var names := path.split("/")
	for name in names.slice(0,-1):
		var found:Array = parent.children.filter(func(child): return child.name==name)
		if found.is_empty():
			parent.children.append({"name":name,"rect":[0,0,2230,1080],"children":[]})
			found = [parent.children.back()]
		parent = found[0]
	node.name = names[-1]
	node.children = node.get("children",[])
	parent.children.append(node)

func plan(without:="") -> Dictionary:
	var tree := {"name":"Root","rect":[0,0,2230,1080],"children":[]}
	put(tree,"Overlay",{"rect":[0,0,2230,1080],"anchor":[0,0,1,1],"image":{"color":[0,0,0,0]}})
	put(tree,"Frame",picture("",[0,0,2230,1080]))
	var tint := {"normal":WHITE,"pressed":WHITE,"disabled":WHITE}
	var y := 0
	for key in Frame.FIELDS:
		put(tree,Frame.FIELDS[key],words("",[300,y,200,25]))
		y += 25
	put(tree,Frame.CLOSE,picture("",[1500,0,90,90],{"button":{"tint":tint.merged({"target":Frame.CLOSE})}}))
	put(tree,Frame.FACE,picture("",[20,20,100,100],{"button":{"tint":tint.merged({"target":Frame.FACE})}}))
	put(tree,Frame.FACE_IMAGE,picture("",[3,3,94,94]))
	put(tree,Frame.CHANGE,picture("",[340,340,180,60],{"button":{}}))
	put(tree,Frame.RESERVE,{"rect":[130,340,190,60],"toggle":{"on":false,"swap":{"target":Frame.RESERVE+"/Face","off":"a/off","on":"a/on"}},
		"children":[picture("Face",[0,0,190,60])]})
	put(tree,Frame.MODEL,{"rect":[130,420,390,400],"raw":{"color":WHITE}})
	for i in Frame.SLOTS.size()+1:
		var slot:String = (Frame.SLOTS+[Frame.LOCKED_SLOT])[i]
		put(tree,Frame.GEAR+slot,picture("",[125*(i%9),210 if i<9 else 850,120,120],{"button":{},
			"children":[words("Item Type Text",[0,35,120,50]),picture("Lock Icon",[0,0,120,120]),words("Durability Text",[39,86,67,20])]}))
	var tabs := []
	# Thứ tự khai báo khác thứ tự nhìn thấy, như prefab thật.
	for key in ["info","details","standing","titles"]:
		var header:String = "Frame/Tab Header/"+key
		put(tree,header,{"rect":[1700,200+170*tabs.size(),100,160],"toggle":{"on":false},"children":[picture("Face",[0,0,100,160])]})
		tabs.append({"header":header,"content":Frame.PAGES[key],"off":"a/off","on":"a/on"})
	var frame:Dictionary = tree.children[1]
	frame.children.append({"name":"Right Tab Panel","rect":[900,200,750,800],"tabs":tabs,"children":[]})
	for key in Frame.PAGES:
		put(tree,Frame.PAGES[key],{"rect":[0,0,750,800],"hidden":true,"children":[words("Prefab Part",[0,0,50,50])]})
	for child in frame.children:
		if child.name=="Right Tab Panel":
			child.children[0].rect = [0,0,750,800]
	if without:
		put(tree,without,{"rect":[0,0,1,1]})
		var parent:Dictionary = tree
		for name in without.split("/").slice(0,-1):
			parent = parent.children.filter(func(child): return child.name==name)[0]
		parent.children = parent.children.filter(func(child): return child.name!=without.get_file())
	return {"canvas":Vector2(2230,1080),"root":tree,"sprites":{"a/off":[0,0,8,8],"a/on":[8,0,8,8]},"font":null,
		"sheet":ImageTexture.create_from_image(Image.create(16,8,false,Image.FORMAT_RGBA8))}

func opened(kind=Dressed) -> Control:
	var ui = kind.new()
	root.add_child(ui)
	ui.show()
	ui.layout(Vector2(root.size))
	return ui

func tap(control:Control):
	await process_frame
	var point:Vector2 = control.get_global_transform()*(control.size/2)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func stats(left:=7) -> Dictionary:
	var values := {17:{5:-10,2:0}}
	for i in range(1,17):
		values[i] = i
	values[1] = left
	return values

# Nhân vật giả: bộ chính có vũ khí và giày, bộ dự phòng chỉ có mũ.
func dressed_role(ui,extra:={}):
	var goods := []
	for row in [[1,10,3],[2,11,4],[3,12,100]]:
		goods.append({1:row[0],2:row[1],3:row[2],7:0,9:1,10:1,11:-1,12:75,13:4})
	var session := {"goods":goods,"local_id":9,"name":"Tên Dài","vitals":{"level":37},"faction":2,"honor":10,"prestige":21,"wealth":1234567}
	session.merge(extra,true)
	var spare:bool = ui.gear.reserve.button_pressed
	var state := Gear.snapshot(session,spare)
	var card := Gear.build(state,{"factions":{"2":{"Name":"Phái","Elemental":4}}},{4:{"name":"Hỏa"}},{},0)
	for pos in card.gear:
		card.slots[pos] = {"source":card.gear[pos],"name":"Món %d"%pos,"color":Color.WHITE,"count":1,"id":card.gear[pos][2],"icon":[],"strong":75,"equip":true}
	var kinds := {}
	for id in [10,11,12]:
		kinds[str(id)] = {"IsEquip":true,"DetailType":1}
	Gear.prepare(card,kinds,{})
	ui.gear.display_own(card,{},state)
	return card

func run():
	root.size = Vector2i(1280,720)
	await process_frame
	Dressed.plan = plan()
	old_pack()
	behaviour()
	await opening()
	await pages()
	await equipment()
	await spectator()
	await screens()
	in_view()
	in_module()
	real_pack()
	if failures==0:
		print("PASS role window: old packs, open and close, header, tabs, reserve set, 17 slots, spectator and scaling")
	quit(failures)

# Gói cũ, gói thiếu node và gói mới hơn: giữ bảng cũ, mọi nút cũ còn dùng được.
func old_pack():
	var ui = opened(Profile)
	for layout in [{},plan(Frame.CHANGE),plan(Frame.MODEL),plan(Frame.FIELDS.pk),plan(Frame.PAGES.titles)]:
		ui.dress(layout)
		check(ui.window==null,"incomplete layout keeps the old panel")
	ui.receive({1:stats(),2:true})
	dressed_role(ui)
	check(ui.panel.visible and ui.panel.size==Vector2(638,465) and ui.face.visible and ui.swap.visible and ui.points.visible,"old panel")
	check(ui.gear.identity.visible and ui.gear.identity.text.contains("37") and ui.gear.equipment[0].text=="Mũ","old header and slots")
	check(ui.panel.position==(Vector2(root.size)-ui.panel.size)/2,"old panel is centered")
	ui.swap.pressed.emit()
	check(ui.events==[{"op":"swap_set"}],"old swap")
	ui.free()

# Các bài test hành vi có sẵn phải đạt y nguyên trên khung mới, gồm behavior-differences 04.
func behaviour():
	preload("res://tests/profile_gear.gd").run(root,Dressed,Gear,preload("res://src/infra/network/driver/bag_modify.gd"),
		preload("res://src/infra/network/driver/warehouse.gd"))
	preload("res://tests/role_allocation.gd").run(root,Dressed)
	preload("res://tests/role_part.gd").run(root,Dressed,preload("res://src/ui/hud/meters.gd"),preload("res://src/ui/nearby.gd"))

func opening():
	var ui = opened()
	var window = ui.window
	check(window!=null and not ui.panel.visible,"starts closed")
	check(window.at(Frame.FIELDS.name).text=="","sample text is cleared")
	ui.receive({1:stats(),2:false})
	check(not ui.panel.visible,"a plain update does not open")
	ui.receive({1:stats(),2:true})
	check(ui.panel.visible and window.is_visible_in_tree() and ui.events.is_empty(),"opens without another request")
	for node in ui.plain:
		check(not node.visible,"old control is hidden")
	var card = dressed_role(ui)
	ui.update_mode(0,5)
	var shown := {}
	for key in Frame.FIELDS:
		shown[key] = window.at(Frame.FIELDS[key]).text
	check(shown=={"name":"Tên Dài","level":"37","pk":"5","wealth":"123","school":"Phái","element":"Hỏa","prestige":"21","honor":"10"},"header %s"%shown)
	for key in Frame.FIELDS:
		var color:Color = window.at(Frame.FIELDS[key]).get_theme_color("font_color")
		check(color==(card.color if key in ["school","element"] else Color(0,1,0,1)),"color of "+key)
	var art := {"A":GradientTexture1D.new()}
	ui.update_face(9,1,{"1":{"SpriteName":"A"}},art)
	check(window.at(Frame.FACE_IMAGE).texture==art.A,"portrait")
	await tap(window.press(Frame.FACE))
	check(ui.picker.visible,"portrait opens the picker")
	ui.populate({"1":{"ID":1,"Sex":0,"SpriteName":"A"}},art,0)
	ui.list.get_child(0).pressed.emit()
	check(ui.events==[{"op":"portrait","id":1}] and not ui.picker.visible,"portrait choice")
	ui.events.clear()
	await tap(window.press(Frame.CHANGE))
	check(ui.events==[{"op":"swap_set"}],"swap set")
	ui.events.clear()
	await tap(window.press(Frame.CLOSE))
	check(not ui.panel.visible and window.at(Frame.FIELDS.name).text=="" and ui.gear.state.is_empty(),"close clears the role")
	ui.free()

func pages():
	var ui = opened()
	var window = ui.window
	ui.receive({1:stats(),2:true})
	ui.update_resources({"values":[50,75,9],"limits":[100,100,10]},[27,36],{"ids":{}})
	var parts := {"info":ui.points,"details":ui.tabs.extra,"standing":ui.standing,"titles":ui.titles}
	var only := func(key:String):
		for name in parts:
			check(parts[name].is_visible_in_tree()==(name==key),"%s while %s is open"%[name,key])
		check(ui.tabs.fields.is_visible_in_tree()==(key=="info"),"stats while "+key)
		for name in Frame.PAGES:
			check(window.at(Frame.PAGES[name]+"/Prefab Part").visible==false,"prefab content is replaced")
	only.call("info")
	check(ui.values.text.contains("Điểm còn lại  7") and is_equal_approx(ui.tabs.bars[0].value,0.5),"stats")
	check(not ui.tabs.repair.is_visible_in_tree() and not ui.tabs.switch_tab.is_visible_in_tree(),"buttons without a Unity counterpart")
	# Chỉ tab Nhân Vật hỏi lại máy chủ, và chỉ khi chuyển từ tab khác sang.
	for step in [["info",[]],["details",[]],["standing",[]],["titles",[]],["titles",[]],["info",[{"op":"profile"}]],["info",[]]]:
		await tap(window.tab_button(step[0]))
		check(window.page==step[0] and ui.page==step[0],"page "+step[0])
		check(ui.events==step[1],"requests after %s: %s"%[step[0],ui.events])
		only.call(step[0])
		ui.events.clear()
	# UIRoleInfo_AttributesTab.Build nối thêm mỗi lần mở lại, giữ như bản Unity.
	await tap(window.tab_button("details"))
	check(ui.tabs.entries.get_child_count()==4,"details append as in Unity")
	await tap(window.tab_button("standing"))
	ui.standing.refresh([{"Id":1,"Name":"Nhóm","Class":[{"Id":1,"Name":"Quân","Level":[{"Id":1,"LevelUp":100}]}]}],[{1:101,2:1,3:30}],1,2,30000)
	check(ui.standing.list.item_count==2 and ui.standing.list.get_item_text(1).contains("30/100"),"standing list")
	await tap(window.tab_button("titles"))
	ui.titles.update_list([1,2],1,{"1":{"Text":"Một","Description":"A"},"2":{"Text":"Hai","Description":"B"}})
	ui.titles.select(1)
	await tap(ui.titles.apply)
	check(ui.titles.events==[{"op":"title","id":2}],"set title")
	ui.titles.events.clear()
	ui.panel.hide()
	check(ui.page=="info" and window.page=="info" and ui.tabs.entries.get_child_count()==0 and ui.events.is_empty(),"close returns to the first tab")
	ui.receive({1:stats(),2:true})
	only.call("info")
	await tap(ui.points)
	check(ui.allocation.visible and ui.veil.visible and ui.allocation.left()==7,"potential points")
	await tap(window.tab_button("titles"))
	check(ui.page=="info","the point window blocks the panel behind it")
	ui.allocation.ask("close")
	check(not ui.allocation.visible and not ui.veil.visible,"point window closes")
	ui.free()

func equipment():
	var ui = opened()
	var window = ui.window
	var gear = ui.gear
	ui.receive({1:stats(),2:true})
	dressed_role(ui)
	for i in 17:
		var slot:Control = gear.equipment[i]
		check(slot.get_global_rect().is_equal_approx(window.at(Frame.GEAR+Frame.SLOTS[i]).get_global_rect()),"slot area %d"%i)
		check(window.at(Frame.GEAR+Frame.SLOTS[i]+Frame.SLOT_CAPTION).visible==(i not in [3,4]),"caption %d"%i)
		check(not window.at(Frame.GEAR+Frame.SLOTS[i]+"/Durability Text").visible,"prefab sample data %d"%i)
		await tap(slot)
		var asked:Array = gear.events.map(func(event): return [event.op,event.row[1],event.actions.map(func(action): return action.label)])
		check(asked==([["inspect_item",{3:1,4:2}[i],["Tháo xuống","Quảng bá"]]] if i in [3,4] else []),"tap slot %d %s"%[i,asked])
		if i==3:
			var first:Dictionary = gear.events[0].actions[0].intent
			gear.events.clear()
			gear.act(first)
			check(gear.events.size()==1 and gear.events[0].op=="bag_modify" and gear.events[0].item.db==1,"take off")
			gear.events.clear()
			# behavior-differences 04: thẻ mở từ bộ chính không còn hiệu lực sau khi đổi bộ.
			await tap(window.press(Frame.RESERVE))
			gear.act(first)
			check(gear.events.is_empty(),"stale card before the new set arrives")
			dressed_role(ui)
			gear.act(first)
			check(gear.events.is_empty() and gear.slots.has(0) and not gear.slots.has(3),"stale card on the reserve set")
			await tap(window.press(Frame.RESERVE))
			dressed_role(ui)
		gear.events.clear()
	await tap(window.at(Frame.GEAR+Frame.LOCKED_SLOT))
	check(gear.events.is_empty() and ui.events.is_empty(),"locked slot")
	# Trạng thái Dự phòng giữ qua các lần mở bảng, như Global.Data.ShowReserveEquip.
	var face := Frame.RESERVE+"/Face"
	await tap(window.press(Frame.RESERVE))
	check(gear.reserve.button_pressed and window.at(face).texture.region.position.x==8,"reserve on")
	ui.panel.hide()
	ui.receive({1:stats(),2:true})
	check(gear.reserve.button_pressed and window.press(Frame.RESERVE).button_pressed and window.at(face).texture.region.position.x==8,"reserve survives closing")
	gear.reserve.button_pressed = false
	check(not window.press(Frame.RESERVE).button_pressed and window.at(face).texture.region.position.x==0,"logout resets the button")
	# Hình nhân vật theo camera 200x200 của Unity, không phóng theo kích thước hình.
	dressed_role(ui)
	gear.skin = {"Armor":"1"}
	var sheet := ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	gear.animate([[[0,sheet,[0,0,40,90,-20,-70],5]]])
	check(gear.stretch.is_equal_approx(Vector2(390,400)/200) and gear.origin.is_equal_approx(Vector2(195,200)+Vector2(0,40)),"model placement")
	check(gear.clip_contents and gear.get_global_rect().is_equal_approx(window.at(Frame.MODEL).get_global_rect()),"model area")
	ui.free()

# Khán giả chỉ xem, dù chế độ xem bật trước hay sau khi có bố cục.
func spectator():
	for early in [true,false]:
		var ui = opened(Profile)
		if early:
			ui.read_only()
		ui.dress(plan())
		if not early:
			ui.read_only()
		var window = ui.window
		ui.receive({1:stats(),2:true})
		dressed_role(ui)
		await tap(window.press(Frame.CHANGE))
		await tap(window.press(Frame.FACE))
		check(not window.at(Frame.CHANGE).visible and not ui.picker.visible and ui.events.is_empty(),"no swap and no portrait change")
		await tap(window.press(Frame.RESERVE))
		check(ui.gear.reserve.button_pressed and ui.events.is_empty(),"reserve set is only a view")
		await tap(window.tab_button("titles"))
		ui.titles.update_list([1],2,{"1":{"Text":"Một","Description":"A"}})
		check(ui.titles.is_visible_in_tree() and not ui.titles.apply.visible,"titles without the button")
		await tap(window.tab_button("info"))
		check(ui.events==[{"op":"profile"}] and not ui.tabs.repair.visible,"only the local open request")
		await tap(ui.points)
		check(ui.allocation.visible and not ui.allocation.accept.visible and not ui.allocation.rows[0][2].visible,"points without buttons")
		ui.free()

func screens():
	var ui = opened()
	ui.receive({1:stats(),2:true})
	for screen in [Vector2(1280,1153),Vector2(1280,800),Vector2(1600,720),Vector2(1280,720)]:
		ui.layout(screen)
		await process_frame
		var bounds := Rect2(Vector2.ZERO,screen)
		check(ui.panel.get_rect()==bounds,"panel covers %s"%screen)
		for node in [ui.window.press(Frame.CLOSE),ui.window.tab_button("titles"),ui.gear.equipment[16],ui.points,ui.allocation]:
			check(bounds.encloses(node.get_global_rect()),"%s inside %s"%[node,screen])
	ui.free()

func in_view():
	var view = preload("res://src/ui/view.gd").new()
	root.add_child(view)
	view.open({},{"role_info":plan()})
	view.layout(Vector2(1280,720))
	check(view.profile.window!=null and view.role_previews.has(view.profile.gear),"view hands the layout over")
	var window = view.profile.window
	view.open({},{"role_info":plan()})
	check(view.profile.window==window,"a second open keeps the window")
	view.free()
	view = preload("res://src/ui/view.gd").new()
	root.add_child(view)
	view.open({})
	check(view.profile.window==null,"old pack in view")
	view.free()

# Đường đi thật: infra trả Assets.visuals.panels, gốc gọi Screen.open(), module ui tự dựng khung.
func in_module():
	for panels in [{},{"role_info":plan()}]:
		var ui = preload("res://src/ui/module.gd").make()
		root.add_child(ui)
		var assets := Assets.new()
		assets.visuals = {"panels":panels} if panels else {}
		ui.screen().open(assets)
		check((ui.state.view.profile.window!=null)==(not panels.is_empty()),"module opens %s"%[panels.keys()])
		ui.free()

# Prefab thật phải còn đủ node mà role_window.gd cần. CI không có gói nội dung nên bỏ qua.
func real_pack():
	var path := ProjectSettings.globalize_path("res://").path_join("../out/http/v2/world.zip").simplify_path()
	if not FileAccess.file_exists(path):
		print("SKIP real role_info layout: no out/http/v2/world.zip")
		return
	var zip := ZIPReader.new()
	assert(zip.open(path)==OK)
	var panels := preload("res://src/infra/content/panel_layouts.gd").read(zip)
	var window := Frame.new()
	check(panels.has("role_info") and window.build(panels.role_info),"prefab still has every node")
	for i in 17:
		check(window.specs[Frame.GEAR+Frame.SLOTS[i]+Frame.SLOT_CAPTION].text.value==preload("res://src/ui/role_preview.gd").POSITIONS[i],"slot order %d"%i)
	window.free()
	print("PASS real role_info layout")
