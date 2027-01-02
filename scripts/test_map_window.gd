extends SceneTree
# Bảng Bản Đồ trên khung dựng từ prefab, và phần tránh bàn phím dùng chung cho mọi ô nhập.
# Bố cục ở đây tự viết, chỉ dùng chung tên node với prefab thật. Mọi lần bấm đều là chạm thật qua cửa sổ.
const LocalMap = preload("res://src/ui/local_map.gd")
const Frame = preload("res://src/ui/map_window.gd")
const Lift = preload("res://src/ui/keyboard_lift.gd")
const WHITE := [1.0,1.0,1.0,1.0]
var failures := 0

func _initialize():
	run.call_deferred()

# Vùng vẽ của client. Cửa sổ 2504×2256 chỉ có 1280×1153 đơn vị vì giao diện co giãn theo cỡ gốc 1280×720.
func view_size() -> Vector2:
	return root.get_visible_rect().size

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR map window: "+label)

func words(box:Array,value:="mẫu") -> Dictionary:
	return {"rect":box,"text":{"value":value,"size":26.0,"color":WHITE,"align":["center","middle"],"wrap":false,"overflow":"show"}}

func picture(box:Array,extra:={}) -> Dictionary:
	return {"rect":box,"image":{"sprite":"a/off","color":WHITE}}.merged(extra)

# Thêm node vào cây theo đường dẫn, tự tạo các node cha còn thiếu.
func put(tree:Dictionary,path:String,node:Dictionary):
	var parent := tree
	var names := path.split("/")
	for name in names.slice(0,-1):
		var found:Array = parent.children.filter(func(child): return child.name==name)
		if found.is_empty():
			parent.children.append({"name":name,"rect":[0,0,1588,999],"children":[]})
			found = [parent.children.back()]
		parent = found[0]
	node.name = names[-1]
	node.children = node.get("children",[])
	parent.children.append(node)

func plan(without:="") -> Dictionary:
	var tree := {"name":"Root","rect":[0,0,2230,1080],"children":[]}
	put(tree,"Frame",picture([321,40.5,1588,999]))
	put(tree,Frame.CLOSE,picture([1480,0,90,90],{"button":{}}))
	put(tree,Frame.PLACE,words([100,900,600,40]))
	var tabs := []
	for i in 4:
		tabs.append({"header":Frame.TABS+"/Tab Headers/Tab %d"%i,"content":Frame.PAGES[i],"on":"a/on","off":"a/off"})
	put(tree,Frame.TABS,{"rect":[0,0,1588,999],"tabs":tabs})
	for i in 4:
		put(tree,tabs[i].header,{"rect":[60+i*200,90,190,60],"button":{},"children":[picture([0,0,190,60],{"name":"Face","children":[]})]})
		put(tree,Frame.PAGES[i],{"rect":[0,0,1588,999]})
		put(tree,Frame.PAGES[i]+Frame.BOARD,{"rect":[43,155,938.5,687.576 if i==0 else 772.6],"hold":true})
	for i in 2:
		put(tree,Frame.FIELDS[i],{"rect":[1000+i*150,0,130,50]})
		put(tree,Frame.FIELDS[i]+"/Placeholder",words([0,0,130,50],"XY"[i]))
		put(tree,Frame.FIELDS[i]+"/Text",words([0,0,130,50]))
	put(tree,Frame.GO,picture([1300,0,150,50],{"button":{}}))
	var inputs:Dictionary = node_at(tree,Frame.GO.get_base_dir())
	inputs.rect = [0,900,1588,50]
	put(tree,Frame.LIST,{"rect":[1016,160,500,680],"hold":true})
	put(tree,Frame.LIST+"/Viewport",{"rect":[0,0,500,680]})
	for template in [Frame.GROUP,Frame.ENTRY]:
		put(tree,template,{"rect":[0,0,500,70]})
		put(tree,template+"/Background",picture([0,0,500,70]))
		put(tree,template+"/Icon",picture([420,15,40,40]))
	put(tree,Frame.GROUP+"/Label",words([30,0,380,70]))
	put(tree,Frame.ENTRY+"/TextMeshPro Text",words([50,0,360,70]))
	for path in Frame.MARKERS.values():
		put(tree,path,{"rect":[0,0,100,20],"children":[picture([40,0,20,20],{"name":"Image"}),words([0,-24,100,24]).merged({"name":"Text"})]})
	for path in [Frame.LEADER,Frame.FLAG,Frame.PATH]:
		put(tree,path,picture([0,0,30,30]))
	put(tree,Frame.GUILDS,{"rect":[1020,460,512,413],"hold":true})
	if without:
		var above := node_at(tree,without.get_base_dir())
		above.children = above.children.filter(func(child): return child.name!=without.get_file())
	return {"canvas":Vector2(2230,1080),"root":tree,"sprites":{"a/off":[0,0,8,8],"a/on":[8,0,8,8],Frame.ARROWS[0]:[0,0,8,8],Frame.ARROWS[1]:[8,0,8,8]},
		"font":null,"sheet":ImageTexture.create_from_image(Image.create(16,8,false,Image.FORMAT_RGBA8))}

func node_at(tree:Dictionary,path:String) -> Dictionary:
	for name in path.split("/"):
		tree = tree.children.filter(func(child): return child.name==name)[0]
	return tree

func opened(layout:Dictionary) -> Control:
	var ui := LocalMap.new()
	root.add_child(ui)
	ui.dress(layout)
	ui.layout(view_size())
	return ui

func touch(point:Vector2,pressed:bool):
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform()*point
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap_at(point:Vector2):
	await process_frame
	await process_frame
	touch(point,true)
	touch(point,false)

# Bảng tự hỏi quái đặc biệt mỗi hai giây, không tính vào kết quả của thao tác.
func acts(ui) -> Array:
	return ui.events.filter(func(item): return item.op!="specials")

func tap(control:Control):
	await process_frame
	await process_frame
	await tap_at(control.get_global_transform()*(control.size/2))

func drag(from:Vector2,to:Vector2):
	touch(from,true)
	for i in 5:
		var event := InputEventScreenDrag.new()
		event.position = root.get_final_transform()*from.lerp(to,(i+1)/5.0)
		event.relative = root.get_final_transform().basis_xform((to-from)/5)
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	touch(to,false)

func art(width:int,height:int) -> Texture2D:
	return ImageTexture.create_from_image(Image.create(width,height,false,Image.FORMAT_RGBA8))

const POINTS := {"monster":[[5,"Bãi",200,300]],"zone":[],"portal":[[6,"Cổng",100,700]],"npc":[[7,"Lính",40,50],[8,"Thợ",60,90]]}

func start(ui) -> int:
	return ui.present({"id":1,"name":"Phượng Tường","hero":Vector2(400,400),"world":Vector2(800,800),"points":POINTS})

func atlas() -> Dictionary:
	return {"current":1,"maps":{"1":{"Name":"Làng"},"2":{"Name":"Trấn"},"3":{"Name":"Đấu"}},
		"colonies":{"1":{"Type":"village","MapFightID":-1,"Star":2,"PosX":600,"PosY":600}},
		"atlas":{"WorldMap":{"ImageFileName":"all","Areas":[{"ID":3,"Name":"Vùng","PosX":600,"PosY":600}],"Places":[]},
			"Areas":[{"ID":3,"ImageFileName":"all","Places":[{"MapCode":1,"IconPosX":600,"IconPosY":600,"IconName":"i","Type":0}],"WayPorts":[]}]},
		"cross":{"Maps":[{"MapName":"Cổng","NPCMapCode":-1,"NPCID":22,"IconName":"i","IconPosX":600,"IconPosY":600,"Type":3}]}}

func run():
	for size in [Vector2i(1280,720),Vector2i(2504,2256),Vector2i(2230,1080)]:
		root.size = size
		await process_frame
		old_pack()
		await local_page()
		await other_pages()
		await failed_world()
		await keyboard_over_map()
		await keyboard_in_client()
	keyboard_everywhere()
	if failures==0:
		print("PASS map window: old packs, close, coordinates, places, tap and drag, four tabs, late and failed world data, keyboard")
	quit(failures)

func old_pack():
	for layout in [{},plan(Frame.CLOSE),plan(Frame.GO),plan(Frame.FIELDS[1]),plan(Frame.PAGES[2]+Frame.BOARD),plan(Frame.LEADER),
			plan(Frame.MARKERS.NPC),plan(Frame.ENTRY+"/Icon"),plan(Frame.GUILDS)]:
		var ui = opened(layout)
		check(ui.window==null,"incomplete layout keeps the old panel")
		start(ui)
		check(ui.title.visible and ui.close.visible and ui.go.visible and ui.toggle.visible and not ui.scroll.cover,"old controls")
		ui.free()

func local_page():
	var ui = opened(plan())
	var window = ui.window
	var token := start(ui)
	check(window!=null and ui.visible and not ui.title.visible and not ui.go.visible and not ui.toggle.visible and not ui.close.visible,"new frame hides the old controls")
	check(window.at(Frame.PLACE).get_parsed_text()=="Phượng Tường (20,20)","place %s"%window.at(Frame.PLACE).get_parsed_text())
	# Hình nhỏ hơn khung được phóng cho kín, hình lớn giữ tỉ lệ như Unity.
	for size in [Vector2i(320,200),Vector2i(400,1400),Vector2i(1800,1475)]:
		ui.receive(token,art(size.x,size.y))
		check(ui.bounds.grow(0.01).encloses(ui.scroll.frame),"picture %s fills the frame"%size)
		check(is_equal_approx(ui.bounds.size.x/size.x,ui.bounds.size.y/size.y),"picture %s keeps its shape"%size)
	check(ui.scroll.zoom==1.0,"a large picture is not enlarged")
	check(window.area(Frame.PAGES[0]+Frame.BOARD).size.is_equal_approx(ui.scroll.frame.size),"picture size matches the prefab")
	ui.follow(1,Vector2(280,404),true)
	check(window.at(Frame.PLACE).get_parsed_text()=="Phượng Tường (14,20)","place follows the role")
	# Chạm vào bản đồ thì đi tới đó, kéo thì chỉ xem.
	ui.events.clear()
	var middle:Vector2 = ui.scroll.frame.get_center()
	var target:Vector2 = ui.unproject(middle)
	await tap_at(middle)
	check(acts(ui).size()==1 and acts(ui)[0].op=="navigate_here" and acts(ui)[0].position.distance_to(target)<1,"tap on the map %s"%[acts(ui)])
	ui.events.clear()
	var before:Vector2 = ui.bounds.position
	drag(middle,middle+Vector2(60,40))
	check(acts(ui).is_empty() and ui.bounds.position!=before,"drag moves the map")
	# Chạm trúng chữ của NPC thì tới chính NPC, kể cả sau khi kéo bản đồ. Cạnh chữ thì vẫn là điểm vừa chạm.
	ui.surface.queue_redraw()
	await process_frame
	await process_frame
	check(not ui.written.is_empty(),"names are remembered")
	var tried := 0
	for row in ui.written:
		ui.scroll.move_to(ui.scroll.frame.get_center()-row[0].get_center())
		ui.surface.position = ui.bounds.position-ui.clipper.position
		var word := Rect2(row[0].position+ui.bounds.position,row[0].size)
		if not ui.scroll.frame.encloses(word):
			continue
		tried += 1
		for spot in [word.get_center(),word.position+word.size*Vector2(0.1,0.5)]:
			ui.events.clear()
			await tap_at(spot)
			check(acts(ui).size()==1 and acts(ui)[0].position in ui.written.map(func(one): return one[1]),"tap a name %s"%[acts(ui)])
		check(ui.aimed(word.get_center())==row[1],"each name leads to its own place")
		var aside := Vector2(word.get_center().x,word.position.y-40)
		check(ui.aimed(aside)==ui.unproject(aside) or ui.written.any(func(one): return Rect2(one[0].position+ui.bounds.position,one[0].size).has_point(aside)),"beside a name is the ground")
	check(tried>0,"some name is on screen: %s %s"%[ui.written,ui.scroll.frame])
	# Nhập tọa độ rồi bấm nút.
	await tap(ui.x_input)
	check(ui.x_input.has_focus() and ui.x_input.virtual_keyboard_type==LineEdit.KEYBOARD_TYPE_NUMBER,"tap X")
	for letter in "15":
		type(letter)
	await tap(ui.y_input)
	check(ui.y_input.has_focus() and ui.y_input.virtual_keyboard_type==LineEdit.KEYBOARD_TYPE_NUMBER,"one tap moves to Y")
	type("9")
	ui.events.clear()
	await tap(window.press(Frame.GO))
	check(acts(ui)==[{"op":"navigate_here","map":1,"position":Vector2(300,180)}],"go to typed place %s"%[acts(ui)])
	ui.x_input.text = "a"
	ui.events.clear()
	await tap(window.press(Frame.GO))
	check(acts(ui).is_empty() and ui.info.text!="" and ui.info.is_visible_in_tree(),"wrong coordinates")
	# Danh sách địa điểm.
	var quick = ui.quick
	check(quick.section.keys()==["npc","monster","portal"],"place groups")
	await tap(quick.column.get_child(0))
	check(quick.section.npc.visible and quick.arrows.npc.texture.region==window.sprite(Frame.ARROWS[1]).region,"open a group")
	await process_frame
	await tap(quick.section.npc.get_child(1))
	ui.handle_places()
	check(acts(ui)==[{"op":"navigate_here","map":1,"position":Vector2(60,90)}],"choose a place %s"%[acts(ui)])
	await tap(window.press(Frame.CLOSE))
	check(not ui.visible and ui.events.is_empty(),"close")
	ui.free()

func type(letter:String):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.unicode = letter.unicode_at(0)
		event.keycode = letter.unicode_at(0)
		root.push_input(event,true)

func other_pages():
	var ui = opened(plan())
	var window = ui.window
	var token := start(ui)
	ui.receive(token,art(900,900))
	ui.events.clear()
	var world = ui.world_map
	var images := {"all":art(1300,1300),"cross":art(1300,1300),"i":art(20,20),"colony-Background":art(1300,1300)}
	# Bấm tab khi chưa có dữ liệu: chỉ hỏi một lần, dữ liệu về thì mở đúng tab bấm sau cùng.
	await tap(window.tab_button(Frame.Tab.WORLD))
	await tap(window.tab_button(Frame.Tab.CROSS))
	check(acts(ui)==[{"op":"open_world","token":token}] and not ui.clipper.visible and not world.visible,"asks for the world once %s"%[acts(ui)])
	ui.show_world(token,atlas(),images)
	check(world.visible and world.selected==-2 and window.at(Frame.PAGES[3]).visible and not ui.quick.visible,"late data opens the last tab")
	for button in [world.back,world.cross,world.land]:
		check(button.modulate.a==0 and button.mouse_filter==Control.MOUSE_FILTER_IGNORE,"old world buttons are gone")
	await tap(window.tab_button(Frame.Tab.WORLD))
	check(world.selected==-1 and window.at(Frame.PAGES[1]).visible,"world tab")
	check(world.frame.grow(0.01).encloses(Rect2(Vector2.ZERO,world.size)) and world.clipper.clip_contents,"world picture fills the frame")
	check(world.get_global_rect().is_equal_approx(window.at(Frame.PAGES[1]+Frame.BOARD).get_global_rect()),"world picture place")
	world.events.clear()
	# Kéo không chọn, chạm mới chọn. Chạm vào vùng rồi vào làng.
	var spot := func(): return world.get_global_transform()*world.project(Vector2(600,600))
	world.scroll.move_to(-world.scroll.content.size*0.2)
	world.follow_scroll()
	var middle:Vector2 = world.get_global_rect().get_center()
	drag(middle,middle+Vector2(-40,-30))
	check(world.selected==-1 and world.events.is_empty(),"drag on the world map only moves it")
	world.center()
	await tap_at(spot.call())
	check(world.selected==3,"open an area")
	await tap_at(spot.call())
	check(world.events==[{"op":"world_travel","destination":1}],"travel to a place %s"%[world.events])
	world.events.clear()
	await tap(window.tab_button(Frame.Tab.WORLD))
	check(world.selected==-1,"the tab returns from an area to the world")
	await place_names(ui)
	await tap(window.tab_button(Frame.Tab.COLONY))
	check(world.selected==-3 and world.events==[{"op":"territories"}],"territories")
	world.populate([{1:7,2:"Bang",3:1,4:"#ff0000",5:0,6:8}])
	check(world.legend.is_visible_in_tree() and world.legend.get_global_rect().position.is_equal_approx(window.at(Frame.GUILDS).get_global_rect().position),"guild list place")
	await tap_at(spot.call())
	check(world.popup.visible,"territory details")
	await tap(world.close_detail)
	check(not world.popup.visible,"territory details close")
	await tap(window.tab_button(Frame.Tab.LOCAL))
	check(not world.visible and ui.clipper.visible and ui.quick.visible and window.at(Frame.PAGES[0]).visible,"back to the local map")
	# Bấm rồi quay lại ngay, dữ liệu về trễ không được giật người chơi sang tab khác.
	ui.events.clear()
	await tap(window.tab_button(Frame.Tab.WORLD))
	await tap(window.tab_button(Frame.Tab.LOCAL))
	ui.show_world(token,atlas(),images)
	check(not world.visible and ui.clipper.visible and window.at(Frame.PAGES[0]).visible,"late data does not steal the tab")
	await tap(window.tab_button(Frame.Tab.WORLD))
	check(ui.events.filter(func(item): return item.op=="open_world").size()==2,"can ask again")
	ui.show_world(token,atlas(),images)
	start(ui)
	check(not world.visible and window.at(Frame.PAGES[0]).visible and ui.clipper.visible,"a new map starts on the first tab")
	ui.free()

func failed_world():
	var ui = opened(plan())
	var token := start(ui)
	ui.receive(token,art(900,900))
	await tap(ui.window.tab_button(Frame.Tab.WORLD))
	ui.show_world(token,atlas(),{})
	check(ui.clipper.visible and ui.quick.visible and ui.window.at(Frame.PAGES[0]).visible and ui.info.text!="","missing pictures return to the first tab")
	ui.free()

# Chạm vào chữ tên thôn cũng đi, kể cả hai đầu chữ nằm ngoài vòng quanh chấm (KiemTheMobile#465).
func place_names(ui):
	var data := atlas()
	for row in [[11,"Thôn Có Tên Rất Dài",300,420],[12,"Trấn Cũng Có Tên Dài",430,400],[13,"Phủ",700,300]]:
		data.maps[str(row[0])] = {"Name":row[1]}
		data.atlas.WorldMap.Places.append({"MapCode":row[0],"IconPosX":row[2],"IconPosY":row[3],"IconName":"i","Type":0})
	ui.show_world(ui.revision,data,{"all":art(1300,1300),"i":art(20,20)})
	var world = ui.world_map
	var id := func(code): return world.spots.filter(func(item): return item.get("id",-1)==code)[0]
	var wide := func(code) -> Rect2: return words_of(world,id.call(code))
	var hit := func(point:Vector2):
		world.events.clear()
		await tap_at(world.get_global_transform()*point)
		return world.events.map(func(item): return item.destination)
	var long:Rect2 = wide.call(11)
	var other:Rect2 = wide.call(12)
	check(long.intersects(other),"two names overlap: %s %s"%[long,other])
	check(await hit.call(Vector2(long.position.x+4,long.get_center().y))==[11],"left end of a name")
	check(await hit.call(Vector2(other.end.x-4,other.get_center().y))==[12],"right end of a name")
	var shared := long.intersection(other)
	check(await hit.call(Vector2(shared.position.x+1,long.position.y+2))==[11],"overlapping names: the nearer one, above")
	check(await hit.call(Vector2(shared.end.x-1,other.end.y-2))==[12],"overlapping names: the nearer one, below")
	for code in [11,12,13]:                                  # chấm vẫn như cũ, kể cả phần vòng ngoài hình
		var dot:Vector2 = world.project(id.call(code).point)
		check(await hit.call(dot)==[code] and await hit.call(dot-Vector2(0,40)*world.factor)==[code],"dot %d"%code)
	check(await hit.call(wide.call(13).get_center()+Vector2(0,70)*world.factor)==[],"beside a name nothing happens")
	var start:Vector2 = world.get_global_transform()*long.get_center()
	drag(start,start+Vector2(-40,-30))
	check(world.events.is_empty(),"dragging from a name only moves the map")
	world.center()
	await tap_at(world.get_global_transform()*world.project(Vector2(600,600)))
	check(world.selected==3,"areas open as before")
	ui.show_world(ui.revision,atlas(),{"all":art(1300,1300),"cross":art(1300,1300),"i":art(20,20),"colony-Background":art(1300,1300)})
	world.events.clear()

# Vùng chữ đo độc lập với mã đang thử.
func words_of(world,item:Dictionary) -> Rect2:
	var font := ThemeDB.fallback_font
	var pixels := maxi(12,roundi(24*world.factor))
	var size := font.get_string_size(item.name,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels)
	return Rect2(world.project(item.point)+Vector2(-size.x/2,42*world.factor-font.get_ascent(pixels)),Vector2(size.x,font.get_height(pixels)))

# Bàn phím giả che nửa dưới. Lớp giao diện dùng chung như trong view.gd.
func lifted() -> Array:
	var layers := Control.new()
	layers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(layers)
	var guard := Lift.new()
	guard.layers = layers
	guard.pretend = 0
	root.add_child(guard)
	guard.set_process(false)
	return [layers,guard]

func keyboard_over_map():
	var pair := lifted()
	var layers:Control = pair[0]
	var guard:Node = pair[1]
	for layout in [plan(),{}]:                               # khung mới và gói cũ
		var ui := LocalMap.new()
		layers.add_child(ui)
		ui.dress(layout)
		ui.layout(view_size())
		var token := start(ui)
		ui.receive(token,art(900,900))
		var button:Button = ui.window.press(Frame.GO) if ui.window else ui.go
		var home:Vector2 = button.get_global_rect().position
		await tap(ui.x_input)
		guard.pretend = view_size().y/2
		guard._process(0.016)
		var edge := view_size().y/2.0+0.5
		for node in [ui.x_input,ui.y_input,button]:
			var box:Rect2 = node.get_global_rect()
			check(box.end.y<=edge and box.position.y>=0,"%s stays above the keyboard: %s"%[node,box])
		# Chạm thẳng sang Y, bàn phím nháy đóng rồi mở lại.
		await tap(ui.y_input)
		check(ui.y_input.has_focus(),"one tap moves from X to Y above the keyboard")
		var held:float = guard.lift
		guard.pretend = 0
		guard._process(0.05)
		check(guard.lift==held,"no jump while the keyboard switches fields")
		guard.pretend = view_size().y/2
		guard._process(0.016)
		ui.x_input.text = "3"
		ui.y_input.text = "4"
		ui.events.clear()
		await tap(button)
		check(acts(ui)==[{"op":"navigate_here","map":1,"position":Vector2(60,80)}],"go while the keyboard is open %s"%[acts(ui)])
		guard.pretend = 0
		guard._process(0.1)
		guard._process(0.15)
		check(layers.position==Vector2.ZERO and button.get_global_rect().position.is_equal_approx(home),"closing the keyboard restores the panel")
		# Ô nhập biến mất cùng bảng khi bàn phím còn mở.
		ui.x_input.grab_focus()
		guard.pretend = view_size().y/2
		guard._process(0.016)
		check(guard.lift>0,"lifted again")
		ui.dismiss()
		guard._process(0.3)
		check(guard.lift==0,"closing the panel restores the layers")
		guard.pretend = 0
		ui.free()
	guard.free()
	layers.free()

func keyboard_everywhere():
	# Fold cao 2256 điểm ảnh thật, giao diện cao 720: bàn phím 1128 điểm là nửa giao diện.
	check(is_equal_approx(Lift.to_view(1128,2256,720),360) and Lift.to_view(10,0,720)==0,"real pixels to view units")
	var pair := lifted()
	var layers:Control = pair[0]
	var guard:Node = pair[1]
	guard.pretend = view_size().y/2
	for kind in [LineEdit,TextEdit]:
		for place in [[10,false],[view_size().y-60,true]]:
			var input:Control = kind.new()
			layers.add_child(input)
			input.position = Vector2(100,place[0])
			input.size = Vector2(200,40)
			input.grab_focus()
			guard._process(0.016)
			check((guard.lift>0)==place[1],"only a covered input is lifted")
			check(input.get_global_rect().end.y<=view_size().y/2.0,"input is visible")
			input.free()
			guard._process(0.3)
			check(guard.lift==0,"restored")
	guard.free()
	layers.free()

# Mọi ô nhập có sẵn trong client: khung chat, thư, gia tộc, bang hội, tìm người chơi, đăng nhập…
func keyboard_in_client():
	var view = preload("res://src/ui/view.gd").new()
	root.add_child(view)
	view.layout(view_size())
	await process_frame
	view.keyboard.pretend = view_size().y/2
	view.keyboard.set_process(false)
	var names := []
	for input in view.layers.find_children("*","LineEdit",true,false)+view.layers.find_children("*","TextEdit",true,false):
		var hidden := []
		var above:Node = input
		while above!=view.layers:
			if above is CanvasItem and not above.visible:
				hidden.append(above)
				above.show()
			above = above.get_parent()
		await process_frame
		if input.focus_mode!=Control.FOCUS_NONE:
			var home:float = on_screen(input).position.y
			input.grab_focus()
			view.keyboard._process(0.016)
			var box := on_screen(input)
			names.append("%s %d→%d"%[owner_of(input),home,box.position.y])
			# Ô nhập cao hơn cả phần còn trống thì giữ mép trên trong màn hình.
			var fits:bool = box.end.y<=view_size().y/2.0+0.5 if box.size.y<view_size().y/2.0 else absf(box.position.y)<0.5
			check(input.has_focus() and fits and box.position.y>=minf(home,0)-0.5,"%s is visible above the keyboard: %s"%[view.get_path_to(input),box])
			input.release_focus()
			view.keyboard._process(0.3)
			check(view.offset.y==0 and is_equal_approx(on_screen(input).position.y,home),"client returns to its place")
		for node in hidden:
			node.hide()
	check(names.size()>50,"inputs found")
	await chat_input(view)
	print("KEYBOARD ",view_size()," ",names)
	view.free()

# Vị trí thật trên màn hình, tính cả phần dời của CanvasLayer mà get_global_rect bỏ qua.
func on_screen(control:Control) -> Rect2:
	return control.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,control.size)

# Tên file của bảng chứa ô nhập, để đọc kết quả.
func owner_of(node:Node) -> String:
	while node and not node.get_script():
		node = node.get_parent()
	return node.get_script().resource_path.get_file() if node else "?"

# Khung chat mở thật, chạm vào ô soạn: cả ô nằm trên bàn phím, đóng bàn phím thì khung chat về đúng chỗ.
func chat_input(view):
	view.chat.show()
	view.chat.panel.show()
	# Client chưa vào game nên màn đăng nhập và màn chờ đang phủ lên trên. Ẩn mọi thứ ngoài khung chat.
	var above:Node = view.chat.panel
	while above!=view.layers:
		for other in above.get_parent().get_children():
			if other!=above and (other is CanvasItem or other is CanvasLayer):
				other.visible = false
		above = above.get_parent()
	await process_frame
	var draft:LineEdit = view.chat.draft
	var home := on_screen(draft)
	await tap(draft)
	check(draft.has_focus(),"tap opens the chat input")
	view.keyboard._process(0.016)
	var raised := on_screen(draft)
	check(home.end.y>view_size().y/2 and raised.end.y<=view_size().y/2+0.5 and raised.position.y>=0,"chat input is above the keyboard: %s → %s"%[home,raised])
	view.keyboard.pretend = 0
	view.keyboard._process(0.3)
	check(on_screen(draft).is_equal_approx(home),"chat returns to its place")
	view.keyboard.pretend = view_size().y/2
	print("CHAT %d→%d"%[home.position.y,raised.position.y])
