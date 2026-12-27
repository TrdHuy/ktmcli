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

# Hai phần có sẵn, nối vào khung mới như profile.gd làm, để chạy lại bài test hành vi của chúng.
class FramedTitles extends "res://src/ui/titles.gd":
	func _ready():
		super()
		window = Frame.new()
		window.build(Dressed.plan)
		add_child(window)

class FramedStanding extends "res://src/ui/standing.gd":
	func _ready():
		super()
		window = Frame.new()
		window.build(Dressed.plan)
		add_child(window)

func _initialize():
	run.call_deferred()

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR role window: "+label)

static func words(name:String,box:Array) -> Dictionary:
	return {"name":name,"rect":box,"text":{"value":"mẫu","size":20.0,"color":[0,1,0,1],"align":["left","middle"],"wrap":false,"overflow":"show"}}

static func picture(name:String,box:Array,extra:={}) -> Dictionary:
	return {"name":name,"rect":box,"image":{"sprite":"a/off","color":WHITE}}.merged(extra)

# Thêm node vào cây theo đường dẫn, tự tạo các node cha còn thiếu.
static func put(tree:Dictionary,path:String,node:Dictionary):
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

# Nội dung bốn tab: chỉ số ở tab đầu, danh sách cuộn với dòng mẫu ở ba tab còn lại.
static func contents(tree:Dictionary):
	put(tree,Frame.PLUS,{"rect":[0,0,750,60],"button":{},"children":[picture("Background",[690,0,60,60])]})
	put(tree,Frame.STATS[0],words("",[190,0,400,50]))
	for i in range(1,12):
		put(tree,Frame.STATS[i],words("",[370*(i/7),300+(i%7)*60,180,50]))
	for i in 3:
		put(tree,Frame.BARS[i],{"rect":[190,70+i*60,500,40],"slider":{"fill":Frame.BARS[i]+"/Fill","value":1.0},
			"children":[picture("Fill",[0,0,500,40],{"anchor":[0,0,1,1]})]})
		put(tree,Frame.BAR_TEXTS[i],words("",[0,0,500,40]))
	put(tree,Frame.ENERGY,words("",[100,250,160,50]))
	put(tree,Frame.POTENTIAL,words("",[450,250,160,50]))
	for list in [Frame.REPUTES,Frame.TITLES,Frame.PROPERTIES]:
		var view:String = list.get_base_dir()
		put(tree,view.get_base_dir(),{"rect":[0,100,750,400],"scroll":{"content":list,"viewport":view,"axes":[false,true]}})
		put(tree,view,{"rect":[0,0,750,400],"anchor":[0,0,1,1],"clip":true})
		put(tree,list,{"rect":[0,0,750,0],"anchor":[0,0,1,0],"flow":{"kind":"column","padding":[0,0,0,0],"gap":5.0}})
	for row in [[Frame.CAMP,50],[Frame.REPUTE,45],[Frame.PROPERTY,60]]:
		put(tree,row[0],{"rect":[0,0,750,row[1]],"hidden":true})
	put(tree,Frame.TITLE,{"rect":[0,0,750,80],"hidden":true,"children":[picture("Background",[0,0,750,80])],
		"toggle":{"on":true,"group":Frame.TITLES,"mark":Frame.TITLE+"/Background",
			"tint":{"target":Frame.TITLE+"/Background","normal":[1,1,1,0],"pressed":WHITE,"disabled":WHITE}}})
	var x := 0
	for path in Frame.ROW_TEXTS:
		var height:float = {Frame.CAMP:50,Frame.REPUTE:45,Frame.PROPERTY:60,Frame.TITLE:80}[path.get_base_dir()]
		put(tree,path,words("",[x%400,0,300,height]))
		x += 200
	put(tree,Frame.ABOUT,words("",[30,560,690,100]))
	put(tree,Frame.CONFIRM,picture("",[400,0,220,60],{"button":{"tint":{"target":Frame.CONFIRM,"normal":WHITE,"pressed":WHITE,
		"disabled":[1,1,1,0.5]}}}))
	for path in [Frame.CHOICE]:
		var node := tree
		for name in path.split("/"):
			node = node.children.filter(func(child): return child.name==name)[0]
		node.rect = [90,720,640,60]

static func plan(without:="") -> Dictionary:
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
		put(tree,Frame.PAGES[key],{"rect":[0,0,750,800],"hidden":true})
	contents(tree)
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
	await lists()
	await equipment()
	await spectator()
	await screens()
	in_view()
	in_module()
	real_pack()
	if failures==0:
		print("PASS role window: old packs, open and close, header, four tabs, long and empty lists, reserve set, 17 slots, spectator and scaling")
	quit(failures)

# Gói cũ, gói thiếu node và gói mới hơn: giữ bảng cũ, mọi nút cũ còn dùng được.
func old_pack():
	var ui = opened(Profile)
	for layout in [{},plan(Frame.CHANGE),plan(Frame.MODEL),plan(Frame.FIELDS.pk),plan(Frame.PAGES.titles),plan(Frame.STATS[4]),
			plan(Frame.TITLE),plan(Frame.PROPERTIES),plan(Frame.CONFIRM)]:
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
	preload("res://tests/profile_gear.gd").run(root,Dressed,Gear,preload("res://src/infra/network/bag_modify.gd"),
		preload("res://src/infra/network/warehouse.gd"))
	preload("res://tests/role_allocation.gd").run(root,Dressed)
	const Identity = preload("res://src/infra/network/identity.gd")
	preload("res://tests/title_selection.gd").run(root,FramedTitles,Identity)
	var standing := FramedStanding.new()
	root.add_child(standing)
	preload("res://tests/role_reputation.gd").run(standing,Identity,preload("res://src/infra/network/proto.gd"),
		[camp(1,"Nhóm",[[1,"Quân",100]]),camp(2,"Trống",[])])
	standing.free()
	preload("res://tests/role_part.gd").run(root,Dressed,preload("res://src/ui/meters.gd"),preload("res://src/ui/nearby.gd"))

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
	var parts := {"info":Frame.STATS[0],"details":Frame.PROPERTIES,"standing":Frame.REPUTES,"titles":Frame.TITLES}
	var only := func(key:String):
		for name in parts:
			check(window.at(parts[name]).is_visible_in_tree()==(name==key),"%s while %s is open"%[name,key])
		for old in [ui.tabs,ui.standing,ui.titles]:
			check(not old.is_visible_in_tree(),"old part is hidden")
		check(ui.points.is_visible_in_tree()==(key=="info") and ui.tabs.visible==(key in ["info","details"]) and ui.standing.visible==(key=="standing") and ui.titles.visible==(key=="titles"),"state while "+key)
	only.call("info")
	var numbers := func(): return Frame.STATS.map(func(path): return window.at(path).text)
	check(numbers.call()==["7","2","3","4","5","6","7","8","9","10","11","12"],"stats %s"%[numbers.call()])
	check(Frame.BAR_TEXTS.map(func(path): return window.at(path).text)==["50/100","75/100","9/10"],"bar texts")
	check(Frame.BARS.map(func(path): return snappedf(window.at(path+"/Fill").anchor_right,0.01))==[0.5,0.75,0.9],"bars")
	check(window.at(Frame.ENERGY).text=="36" and window.at(Frame.POTENTIAL).text=="27","energy and potential")
	# Máy chủ đổi chỉ số lúc bảng đang mở.
	var later := stats(2)
	later[2] = 907
	ui.receive({1:later,2:false})
	ui.update_resources({"values":[100,0,10],"limits":[100,100,10]},[1,2],{"ids":{}})
	check(numbers.call().slice(0,3)==["2","907","3"] and window.at(Frame.BAR_TEXTS[0]).text=="100/100" and window.at(Frame.BARS[1]+"/Fill").anchor_right==0 and window.at(Frame.ENERGY).text=="2","live update")
	ui.receive({1:stats(),2:false})
	# Chỉ tab Nhân Vật hỏi lại máy chủ, và chỉ khi chuyển từ tab khác sang.
	for step in [["info",[]],["details",[]],["standing",[]],["titles",[]],["titles",[]],["info",[{"op":"profile"}]],["info",[]]]:
		await tap(window.tab_button(step[0]))
		check(window.page==step[0] and ui.page==step[0],"page "+step[0])
		check(ui.events==step[1],"requests after %s: %s"%[step[0],ui.events])
		only.call(step[0])
		ui.events.clear()
	# UIRoleInfo_AttributesTab.Build nối thêm mỗi lần mở lại, giữ như bản Unity.
	await tap(window.tab_button("details"))
	check(ui.tabs.entries.get_child_count()==4 and shown(window,Frame.PROPERTY).size()==4,"details append as in Unity")
	check(shown(window,Frame.PROPERTY)[0]==["Symbol '5' not found","-10"],"property %s"%[shown(window,Frame.PROPERTY)[0]])
	await tap(window.tab_button("standing"))
	var camps := [camp(1,"Nhóm",[[1,"Quân",100]]),camp(2,"Trống",[])]
	ui.standing.refresh(camps,[{1:101,2:1,3:30}],1,2,30000)
	check(shown(window,Frame.CAMP)==[["Nhóm"],["Trống"]] and shown(window,Frame.REPUTE)==[["Quân","1","30/100"]],"standing rows")
	check(not ui.standing.overview.is_visible_in_tree(),"totals are only in the header")
	ui.standing.refresh(camps,[{1:101,2:9,3:31}],1,2,30000)
	check(shown(window,Frame.REPUTE)==[["Quân","9","0/0"]],"unknown level as in Unity")
	await tap(window.tab_button("titles"))
	ui.titles.update_list([1,2],1,{"1":{"Text":"Một","Description":"A"},"2":{"Text":"Hai","Description":"B"}})
	var rows:Array = window.rows[Frame.TITLES]
	var marks := func(): return window.rows[Frame.TITLES].map(func(row): return window.at(row+"/Mark Current Title").visible)
	var chosen := func(): return window.rows[Frame.TITLES].map(func(row): return window.at(row+"/Background").is_visible_in_tree() and window.at(row+"/Background").self_modulate.a>0)
	check(marks.call()==[true,false] and chosen.call()==[true,false] and window.at(Frame.ABOUT).text=="A" and window.press(Frame.CONFIRM).disabled,"current title")
	await tap(window.press(Frame.CONFIRM))
	check(ui.titles.events.is_empty(),"the current title cannot be set again")
	await tap(window.press(rows[1]))
	check(chosen.call()==[false,true] and window.at(Frame.ABOUT).text=="B" and not window.press(Frame.CONFIRM).disabled,"choose a title")
	await tap(window.press(rows[1]))
	check(chosen.call()==[false,true],"a second tap keeps the choice")
	await tap(window.press(Frame.CONFIRM))
	await tap(window.press(Frame.CONFIRM))
	check(ui.titles.events==[{"op":"title","id":2}] and window.press(Frame.CONFIRM).disabled,"set title once")
	ui.titles.update_list([1,2],2,{"1":{"Text":"Một","Description":"A"},"2":{"Text":"Hai","Description":"B"}})
	check(marks.call()==[false,true] and chosen.call()==[false,true],"server confirms the title")
	ui.titles.events.clear()
	ui.panel.hide()
	check(ui.page=="info" and window.page=="info" and ui.tabs.entries.get_child_count()==0 and window.rows.is_empty() and window.at(Frame.STATS[1]).text=="" and ui.events.is_empty(),"close returns to the first tab")
	ui.receive({1:stats(),2:true})
	only.call("info")
	await tap(ui.points)
	check(ui.allocation.visible and ui.veil.visible and ui.allocation.left()==7,"potential points")
	await tap(window.tab_button("titles"))
	check(ui.page=="info","the point window blocks the panel behind it")
	ui.allocation.ask("close")
	check(not ui.allocation.visible and not ui.veil.visible,"point window closes")
	ui.free()

func camp(id:int,name:String,classes:Array) -> Dictionary:
	return {"Id":id,"Name":name,"Class":classes.map(func(row): return {"Id":row[0],"Name":row[1],"Level":[{"Id":1,"LevelUp":row[2]}]})}

# Chữ của các dòng sinh từ một mẫu, theo thứ tự hiển thị.
func shown(window,template:String) -> Array:
	var found := []
	for row in window.rows.get(template.get_base_dir(),[]):
		if row.begins_with(template+"@"):
			found.append(Frame.ROW_TEXTS.filter(func(path): return path.get_base_dir()==template).map(func(path): return window.at(row+path.substr(template.length())).text))
	return found

# Không dòng nào đè lên dòng sau, không chữ nào cao hơn dòng của nó.
func check_rows(window,list:String,label:String):
	await process_frame
	await process_frame
	var bottom := -INF
	for row in window.rows.get(list,[]):
		var box:Rect2 = window.at(row).get_global_rect()
		check(box.position.y>=bottom-0.5,label+" rows overlap")
		bottom = box.end.y
		for path in window.texts[row]:
			if window.at(path).visible:
				check(box.grow(0.5).encloses(window.at(path).get_global_rect()),"%s text outside its row: %s"%[label,window.at(path).text])

func swipe(area:Control,distance:float):
	var point := area.get_global_rect().get_center()
	for step in 9:
		var event:InputEventMouse = InputEventMouseMotion.new()
		if step in [0,8]:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = step==0
		else:
			event.relative = Vector2(0,distance/7)
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
			point += event.relative
		event.position = point
		root.push_input(event,true)
	await process_frame

func lists():
	var ui = opened()
	var window = ui.window
	var values := stats()
	values[17] = {}
	for i in 20:
		values[17][i] = -2147483648 if i%3==0 else i
	var longest := "Tên rất dài vượt xa một dòng của bảng và vẫn phải đọc được trọn vẹn từ đầu tới cuối"
	ui.receive({1:values,2:true})
	ui.update_resources({"values":[2147483647,1,1],"limits":[2147483647,1,1]},[2147483647,2147483647],{"ids":{"3":{"Description":longest}}})
	values[2] = 2147483647
	ui.receive({1:values,2:false})
	await process_frame
	for path in [Frame.STATS[1],Frame.BAR_TEXTS[0],Frame.ENERGY,Frame.POTENTIAL]:
		var node:Label = window.at(path)
		check(node.get_minimum_size().x<=window.specs[path].rect[2] and node.size.y<=window.specs[path].rect[3]+0.5 and node.get_line_count()==1,"ten digits fit "+path.get_file())
	await tap(window.tab_button("details"))
	check(shown(window,Frame.PROPERTY).size()==20,"every property")
	await check_rows(window,Frame.PROPERTIES,"properties")
	var tall:Array = window.rows[Frame.PROPERTIES]
	check(window.at(tall[3]).size.y>window.at(tall[2]).size.y,"a long name makes its row taller")
	var scroll:ScrollContainer = window.scroller(Frame.PROPERTIES)
	await swipe(scroll,-140)
	check(scroll.scroll_vertical>0,"drag scrolls the list")
	await tap(window.tab_button("standing"))
	var classes := []
	var entries := []
	for i in 30:
		classes.append([i+1,longest if i==4 else "Lớp %d"%i,2147483647])
		entries.append({1:101+i,2:1,3:2147483646})
	ui.standing.refresh([camp(1,longest,classes),camp(2,"Trống",[])],entries,0,0,0)
	await check_rows(window,Frame.REPUTES,"reputes")
	scroll = window.scroller(Frame.REPUTES)
	await swipe(scroll,-140)
	var before := scroll.scroll_vertical
	entries[0][3] = 5
	ui.standing.refresh([camp(1,longest,classes),camp(2,"Trống",[])],entries,0,0,0)
	await process_frame
	await process_frame
	check(before>0 and scroll.scroll_vertical==before and shown(window,Frame.REPUTE)[0][2]=="5/2147483647","a server update keeps the scroll position")
	ui.standing.refresh([camp(1,"Nhóm",[])],null,0,0,0)
	check(shown(window,Frame.REPUTE).is_empty() and shown(window,Frame.CAMP)==[["Nhóm"]],"no reputation yet")
	await tap(window.tab_button("titles"))
	check(not window.at(Frame.CONFIRM).visible and window.at(Frame.ABOUT).text=="" and shown(window,Frame.TITLE).is_empty(),"no titles yet")
	var records := {}
	for i in 15:
		records[str(i)] = {"Text":longest if i==1 else "Danh hiệu %d"%i,"Description":(longest+". ").repeat(3) if i==1 else "Mô tả"}
	ui.titles.update_list(range(15),1,records)
	await check_rows(window,Frame.TITLES,"titles")
	await tap(window.press(window.rows[Frame.TITLES][1]))
	var about:Label = window.at(Frame.ABOUT)
	await process_frame
	check(about.text.length()>200 and about.get_line_count()*about.get_line_height()<=window.specs[Frame.ABOUT].rect[3],"a long description fits its box")
	scroll = window.scroller(Frame.TITLES)
	await swipe(scroll,-140)
	check(scroll.scroll_vertical>0 and ui.titles.selected==1,"a drag that starts on a row scrolls and does not choose")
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
		check(shown(window,Frame.TITLE).size()==1 and window.at(Frame.TITLES).is_visible_in_tree() and not window.at(Frame.CHOICE).visible,"titles without the button")
		await tap(window.tab_button("info"))
		check(ui.events==[{"op":"profile"}] ,"only the local open request")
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
		check(ui.state.view.profile.window==null and not ui.state.view.fitting.is_empty(),"login screen opens before the windows are dressed")
		ui.state.view.fit(false)                             # màn đăng nhập làm dần, vào game thì làm nốt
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
	if not zip.file_exists("panels.json"):
		print("SKIP real role_info layout: the pack is older than panels.json")
		return
	var panels := preload("res://src/infra/content/panel_layouts.gd").read(zip)
	var window := Frame.new()
	check(panels.has("role_info") and window.build(panels.role_info),"prefab still has every node")
	for i in 17:
		check(window.specs[Frame.GEAR+Frame.SLOTS[i]+Frame.SLOT_CAPTION].text.value==preload("res://src/ui/role_preview.gd").POSITIONS[i],"slot order %d"%i)
	window.free()
	print("PASS real role_info layout")
