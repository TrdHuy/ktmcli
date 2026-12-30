extends SceneTree
# Bộ dựng bảng từ prefab, dùng dữ liệu tự viết. Phần đọc prefab nằm ở test_unity_prefab.py.
const View = preload("res://src/ui/prefab_view.gd")
const Layouts = preload("res://src/infra/content/panel_layouts.gd")
const WHITE := [1.0,1.0,1.0,1.0]
var failures := 0

func _initialize():
	run.call_deferred()

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR prefab view: "+label)

func text(value:String,extra:={}) -> Dictionary:
	return {"value":value,"size":30.0,"color":WHITE,"align":["left","middle"],"wrap":false,"overflow":"show"}.merged(extra,true)

func tint(target:String) -> Dictionary:
	return {"target":target,"normal":[1,1,1,1],"pressed":[0.5,0.5,0.5,1],"disabled":[1,1,1,0.5]}

const ITEM := "Frame/List/View/Items/Item"

# Dòng mẫu của một danh sách chọn một: nút, nền khi được chọn và chữ.
func item() -> Dictionary:
	return {"name":"Item","rect":[0,0,200,40],"hidden":true,"children":[
		{"name":"Glow","rect":[0,0,200,40],"anchor":[0,0,1,1],"image":{"color":[1,1,1,0.5]}},
		{"name":"Name","rect":[10,0,100,40],"anchor":[0,0,0,1],"text":text("mẫu",{"wrap":true})}],
		"toggle":{"on":true,"mark":ITEM+"/Glow","group":"Frame/List/View/Items",
			"tint":{"target":ITEM+"/Glow","normal":[1,1,1,0],"pressed":WHITE,"disabled":[1,1,1,0]}}}

func panel() -> Dictionary:
	var tab := func(name:String,y:int): return {"name":name,"rect":[600,y,50,40],"anchor":[1,0,1,0],"toggle":{"on":false,"tint":tint("Frame/"+name+"/Face")},
		"children":[{"name":"Face","rect":[0,0,50,40],"image":{"sprite":"art/off","color":WHITE}}]}
	var frame := {"name":"Frame","rect":[200,50,600,400],"anchor":[0.5,0.5,0.5,0.5],"image":{"sprite":"art/back","color":WHITE},
		"tabs":[{"header":"Frame/One","content":"Frame/Page 1","off":"art/off","on":"art/on"},
			{"header":"Frame/Two","content":"Frame/Page 2","off":"art/off","on":"art/on"}],
		"children":[
			{"name":"Close","rect":[540,25,20,30],"anchor":[1,0,1,0],"image":{"sprite":"art/edge","sliced":true,"color":WHITE},"button":{"tint":tint("Frame/Close")}},
			{"name":"Send","rect":[10,140,60,30],"image":{"sprite":"art/off","color":WHITE},
				"button":{"swap":{"target":"Frame/Send","normal":"art/on","disabled":"art/off"}}},
			{"name":"Title","rect":[100,10,300,20],"text":text("Tiêu đề",{"style":["upper"]})},
			{"name":"Hint","rect":[100,40,300,50],"text":text("Một hai",{"runs":[["Một",[1,0,0,1]],[" hai",WHITE]]})},
			{"name":"Bar","rect":[10,100,200,20],"slider":{"fill":"Frame/Bar/Fill","value":1.0},
				"children":[{"name":"Fill","rect":[0,0,200,20],"anchor":[0,0,1,1],"image":{"color":[1,0,0,1]}}]},
			tab.call("One",0),tab.call("Two",50),
			{"name":"Page 1","rect":[0,200,100,100],"hidden":true},
			{"name":"Page 2","rect":[0,200,100,100],"hidden":true},
			{"name":"List","rect":[300,200,200,100],"scroll":{"viewport":"Frame/List/View","content":"Frame/List/View/Items","axes":[false,true]},
				"children":[{"name":"View","rect":[0,0,200,100],"anchor":[0,0,1,1],"clip":true,"children":[
					{"name":"Items","rect":[0,0,200,0],"anchor":[0,0,1,0],"flow":{"kind":"column","padding":[0,0,0,0],"gap":6.0},"children":[item()]}]}]},
			{"name":"Cell","rect":[0,0,10,10]},
			{"name":"Cell#2","rect":[20,0,10,10],"raw":{"color":WHITE}}]}
	return {"root":{"name":"Root","rect":[0,0,1000,500],"children":[
		{"name":"Shade","rect":[0,0,1000,500],"anchor":[0,0,1,1],"image":{"color":[0,0,0,0.5]}},frame]},
		"sprites":{"art/back":[0,0,20,20],"art/on":[20,0,10,10],"art/off":[30,0,10,10],"art/edge":[40,0,12,12,3,4,5,2]}}

func built() -> View:
	var data := panel()
	data.merge({"canvas":Vector2(1000,500),"sheet":ImageTexture.create_from_image(Image.create(64,32,false,Image.FORMAT_RGBA8)),"font":null})
	var view := View.new()
	check(view.build(data),"build")
	root.add_child(view)
	return view

func pack(files:Dictionary) -> ZIPReader:
	var path := "user://prefab_view_test.zip"
	var writer := ZIPPacker.new()
	assert(writer.open(path)==OK)
	for name in files:
		writer.start_file(name)
		writer.write_file(files[name])
		writer.close_file()
	writer.close()
	var zip := ZIPReader.new()
	assert(zip.open(path)==OK)
	return zip

# Nút là lớp trong suốt phủ lên hình, nên hiệu ứng nhấn phải làm hình nhúc nhích.
func check_press():
	var clicks = preload("res://src/ui/button_audio.gd").new()
	root.add_child(clicks)
	var view := built()
	var picture:Control = view.nodes["Frame/Close"]
	view.buttons["Frame/Close"].button_down.emit()
	clicks.motion._process(0.1)
	check(picture.offset_transform_enabled and picture.offset_transform_scale.x<1,"hình của nút không co")
	view.free()
	clicks.free()

func run():
	content()
	missing()
	await shape()
	await states()
	await lists()
	held()
	await stamped()
	numbers()
	arranged()
	check_press()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://prefab_view_test.zip"))
	if failures==0:
		print("PASS prefab view, optional content, lookup, scaling, tabs, text and scrolling lists")
	quit(failures)

# Gói cũ và gói hỏng không được làm hỏng lượt tải.
func content():
	var image := Image.create(64,32,false,Image.FORMAT_RGBA8).save_webp_to_buffer()
	var data := panel()
	data.sheet = "panel_a"
	var index := func(change:Dictionary): return JSON.stringify({"schema":1,"canvas":[1000,500],"panels":{"a":data}}.merged(change,true)).to_utf8_buffer()
	check(Layouts.read(pack({"other.json":PackedByteArray([123,125])})).is_empty(),"old pack")
	var found := Layouts.read(pack({"panels.json":index.call({}),"panel_a.webp":image}))
	check(found.has("a") and found.a.sheet.get_size()==Vector2(64,32) and found.a.canvas==Vector2(1000,500),"valid pack")
	check(found.a.font==null,"font is optional")
	var view := View.new()
	check(view.build(found.a) and view.at("Frame/Bar/Fill")!=null,"build from pack")
	view.free()
	check(Layouts.read(pack({"panels.json":index.call({})})).is_empty(),"missing sheet")
	check(Layouts.read(pack({"panels.json":index.call({"schema":2}),"panel_a.webp":image})).is_empty(),"future schema")
	check(Layouts.read(pack({"panels.json":"[]".to_utf8_buffer(),"panel_a.webp":image})).is_empty(),"broken index")
	data.sprites["art/on"] = [60,0,10,10]
	check(Layouts.read(pack({"panels.json":index.call({}),"panel_a.webp":image})).is_empty(),"sprite outside sheet")

func missing():
	var view := View.new()
	check(not view.build({}) and not view.build({"root":{},"sheet":null}),"no data")
	check(view.get_child_count()==0 and view.at("Frame")==null,"empty view")
	view.free()

func rect(view:View,path:String) -> Rect2:
	return view.at(path).get_global_rect()

func shape():
	var view := built()
	check(view.at("Frame/Cell")!=view.at("Frame/Cell#2") and view.at("Frame/Cell#2") is TextureRect,"repeated names")
	check(view.at("Frame/None")==null and view.press("Frame/Bar")==null and view.sprite("art/none")==null,"unknown path")
	check(view.at("Frame/Close") is NinePatchRect and view.at("Frame/Close").patch_margin_top==4 and view.at("Frame/Close").patch_margin_bottom==2,"nine slice")
	check(view.at("Frame/Bar/Fill").texture!=null and view.at("Frame/Cell#2").texture==null,"solid image and runtime image")
	for screen in [Vector2(1000,500),Vector2(2504,2256),Vector2(1920,1200),Vector2(640,360)]:
		view.layout(screen)
		await process_frame
		var factor := minf(screen.x/1000,screen.y/500)
		var frame := rect(view,"Frame")
		check(frame.size.is_equal_approx(Vector2(600,400)*factor),"uniform scale %s"%screen)
		check(frame.get_center().is_equal_approx(screen/2),"centered %s"%screen)
		check(rect(view,"Shade").is_equal_approx(Rect2(Vector2.ZERO,screen)),"stretched %s"%screen)
		check(rect(view,"Frame/Close").is_equal_approx(Rect2(frame.position+Vector2(540,25)*factor,Vector2(20,30)*factor)),"anchored child %s"%screen)
	view.layout(Vector2(1000,500))
	await process_frame
	# Dòng chữ cao hơn ô 20 thì tràn đều hai phía, không lệch khỏi tâm.
	var title := rect(view,"Frame/Title")
	check(title.size.y>=20 and absf(title.get_center().y-(50+10+10))<1.0,"text keeps its center")
	view.free()

func states():
	var view := built()
	check(view.at("Frame/Title").text=="Tiêu đề","text")
	view.write("Frame/Title","đổi tên")
	check(view.at("Frame/Title").text=="ĐỔI TÊN","write keeps style")
	check(view.at("Frame/Hint").get_parsed_text()=="Một hai","colored runs")
	view.write("Frame/Hint","khác")
	check(view.at("Frame/Hint").get_parsed_text()=="khác","write colored text")
	view.fill("Frame/Bar",0.25)
	await process_frame
	check(is_equal_approx(view.at("Frame/Bar/Fill").size.x,50),"bar")
	check(view.at("Frame/Page 1").visible and not view.at("Frame/Page 2").visible,"first tab")
	view.press("Frame/Two").pressed.emit()
	check(view.at("Frame/Page 2").visible and not view.at("Frame/Page 1").visible,"second tab")
	check(view.at("Frame/Two/Face").texture.region==Rect2(20,0,10,10) and view.at("Frame/One/Face").texture.region==Rect2(30,0,10,10),"tab art")
	var close := view.press("Frame/Close")
	close.button_down.emit()
	check(view.at("Frame/Close").self_modulate==Color(0.5,0.5,0.5,1),"pressed tint")
	close.button_up.emit()
	check(view.at("Frame/Close").self_modulate==Color.WHITE,"released tint")
	check(view.at("Frame/Send").texture.region==Rect2(20,0,10,10),"button art comes from its state, not from the prefab picture")
	view.enable("Frame/Send",false)
	check(view.at("Frame/Send").texture.region==Rect2(30,0,10,10) and view.press("Frame/Send").disabled,"locked button art")
	view.enable("Frame/Send",true)
	check(view.at("Frame/Send").texture.region==Rect2(20,0,10,10),"unlocked button art")
	# Chạm thật: hình trong nút nhường cho nút, nền chặn chạm xuống phía dưới.
	view.layout(Vector2(root.size))
	await process_frame
	var pressed := [0]
	view.press("Frame/One").pressed.connect(func(): pressed[0] += 1)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = rect(view,"Frame/One/Face").get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
	check(pressed[0]==1 and view.at("Frame/Page 1").visible,"tap reaches the tab")
	check(view.at("Shade").mouse_filter==Control.MOUSE_FILTER_STOP,"background blocks taps")
	view.free()

func lists():
	const LIST := "Frame/List/View/Items"
	var view := built()
	view.layout(Vector2(root.size))
	check(view.scroller(LIST) is ScrollContainer and not view.at(ITEM).visible,"template stays hidden")
	var rows := []
	for i in 6:
		rows.append(view.add(ITEM))
		view.write(rows[i]+"/Name","Dòng dài phải xuống nhiều hàng mới đủ chỗ" if i==1 else "Ngắn")
	await process_frame
	await process_frame
	check(view.at(ITEM+"/Name").text=="mẫu" and view.at(rows[0]+"/Name").text=="Ngắn","a copy does not touch its template")
	var heights := rows.map(func(row): return view.at(row).size.y)
	check(heights[0]==40 and heights[1]>40 and view.at(rows[1]+"/Name").size.y==heights[1],"long text makes its row taller %s"%[heights])
	for i in range(1,6):
		check(is_equal_approx(view.at(rows[i]).position.y,view.at(rows[i-1]).position.y+heights[i-1]+6),"row %d follows the previous one"%i)
	view.write(rows[1]+"/Name","Ngắn")
	await process_frame
	await process_frame
	check(view.at(rows[1]).size.y==40,"row shrinks back")
	# Nhóm chỉ có một dòng được chọn, và dòng đó giữ nền đậm sau khi nhả tay.
	var glow := func(): return rows.map(func(row): return view.at(row+"/Glow").visible and view.at(row+"/Glow").self_modulate.a==0.5)
	check(not glow.call().has(true),"nothing is chosen at first")
	for i in [2,0,0]:
		view.press(rows[i]).button_down.emit()
		view.press(rows[i]).button_pressed = true
		view.press(rows[i]).button_up.emit()
		check(glow.call().find(true)==i and glow.call().count(true)==1,"only row %d is chosen"%i)
	view.enable(rows[3],false)
	check(view.press(rows[3]).disabled and view.at(rows[3]+"/Glow").self_modulate.a==0,"disabled tint")
	view.clear(LIST)
	check(view.at(rows[0])==null and view.press(rows[0])==null and view.at(ITEM)!=null and view.at(LIST).get_child_count()==1,"clear keeps the template")
	var again := view.add(ITEM)
	check(again not in rows and view.at(again).visible,"add after clear")
	view.free()

# Phần "hold": chỉ dựng khung rỗng không chặn chạm, số đo và hình của node bên trong vẫn tra được. Chữ nhiều màu ghi lúc chạy.
func held():
	var data := panel()
	var list:Dictionary = data.root.children[1].children.filter(func(child): return child.name=="List")[0]
	list.hold = true
	data.merge({"canvas":Vector2(1000,500),"sheet":ImageTexture.create_from_image(Image.create(64,32,false,Image.FORMAT_RGBA8)),"font":null})
	var view := View.new()
	view.mixed = ["Frame/Title"]
	check(view.build(data),"build with a held part")
	root.add_child(view)
	check(view.at("Frame/List").get_child_count()==0 and view.at("Frame/List").mouse_filter==Control.MOUSE_FILTER_IGNORE,"held part is empty")
	check(view.at(ITEM)==null and view.specs[ITEM].rect==[0,0,200,40] and view.specs[ITEM+"/Name"].has("text"),"held template keeps its numbers")
	view.write_runs("Frame/Title",[["Tên",Color.GREEN],[" (1,2)",Color.YELLOW]])
	check(view.at("Frame/Title").get_parsed_text()=="Tên (1,2)","two colors")
	check(view.box("art/edge").get_texture_margin(SIDE_TOP)==data.sprites["art/edge"][5] and view.box("art/none")==null,"box from a sprite")

# Nhân bản mẫu của phần "hold" vào khung bên gọi tạo. Tên dài đẩy hàng dưới xuống, không đè lên nhau.
func stamped():
	var data := panel()
	var list:Dictionary = data.root.children[1].children.filter(func(child): return child.name=="List")[0]
	list.hold = true
	const CARD := "Frame/List/Card"
	list.children = [{"name":"Card","rect":[5,5,200,100],"hidden":true,"flow":{"kind":"column","padding":[0,0,0,0],"gap":4.0},"button":{},"children":[
		{"name":"Name","rect":[0,20,200,40],"text":text("mẫu",{"wrap":true,"size":20.0})},
		{"name":"Price","rect":[0,64,200,30],"flow":{"kind":"row","padding":[0,0,0,0],"gap":5.0},"children":[
			{"name":"Label","rect":[0,0,50,30],"text":text("Giá",{"size":20.0})},
			{"name":"Icon","rect":[60,0,30,30],"image":{"sprite":"art/on","color":WHITE}}]}]}]
	data.merge({"canvas":Vector2(1000,500),"sheet":ImageTexture.create_from_image(Image.create(64,32,false,Image.FORMAT_RGBA8)),"font":null})
	var view := View.new()
	view.mixed = [CARD+"/Price/Label"]
	check(view.build(data),"build with a held card")
	root.add_child(view)
	var holder := HBoxContainer.new()
	view.seat("Frame/List",holder)
	var cards := [view.stamp(CARD,holder),view.stamp(CARD,holder)]
	check(holder.get_child_count()==2 and view.at(cards[0]).visible and view.at(cards[0]).custom_minimum_size==Vector2(200,100) and view.press(cards[1])!=null,"two copies")
	view.write(cards[0]+"/Name","Ngắn")
	view.write(cards[1]+"/Name","Tên rất dài phải xuống dòng mới đủ chỗ trong thẻ")
	for card in cards:
		view.write_runs(card+"/Price/Label",[["12 Vạn",Color.YELLOW],["15",Color.RED,true]])
		view.stack(card+"/Price")
		view.stack(card)
	await process_frame
	var tops := []
	for card in cards:
		var name:Label = view.at(card+"/Name")
		var price:Control = view.at(card+"/Price")
		tops.append(price.position.y)
		check(name.position.y>=0 and name.position.y+name.get_minimum_size().y<=price.position.y+0.5 and price.position.y+price.size.y<=100.5,"name and price fit the card")
		var label:Control = view.at(card+"/Price/Label")
		check(label is RichTextLabel and label.get_parsed_text()=="12 Vạn15" and view.at(card+"/Price/Icon").position.x>=label.size.x+5-0.5,"icon follows the price")
	check(tops[1]>tops[0],"a long name pushes the price down %s"%[tops])
	view.discard(cards[0],holder)
	check(holder.get_child_count()==1 and view.at(cards[0])==null and view.at(cards[1])!=null,"discard one copy")
	view.free()

# Chữ một dòng dài hơn ô thì thu nhỏ, ghi chữ ngắn lại thì về cỡ cũ.
func numbers():
	var view := built()
	view.write("Frame/Title","1".repeat(12))
	var usual:int = view.at("Frame/Title").get_theme_font_size("font_size")
	view.write("Frame/Title","1".repeat(26))
	var small:int = view.at("Frame/Title").get_theme_font_size("font_size")
	check(small<usual and small>=int(usual*View.SMALLEST) and view.at("Frame/Title").get_minimum_size().x<=300,"long number shrinks %d %d"%[usual,small])
	view.write("Frame/Title","12")
	check(view.at("Frame/Title").get_theme_font_size("font_size")==usual,"short number returns to its size")
	view.free()

# Control của bên gọi nhận chỗ, kiểu chữ và khoảng cách của node trong phần "hold", kể cả khi đường dẫn đi lên.
func arranged():
	var made := preload("prefab_fixture.gd").new()
	made.put("Page",{"rect":[10,20,400,300],"hold":true})
	made.put("Page/Rows",{"rect":[5,6,300,200],"flow":{"kind":"column","padding":[0,0,0,0],"gap":7.0}})
	made.words("Page/Rows/Row/Name",[30,40,120,50],{"align":["right","middle"]})
	made.tree.children[0].children[0].children[0].rect = [1,2,280,90]
	var view := View.new()
	check(view.build(made.layout()) and view.at("Page/Rows")==null,"held page has no nodes")
	var nodes := [VBoxContainer.new(),Label.new()]
	nodes[1].hide()
	view.arrange("Page/Rows/Row",[["/../../Rows",nodes[0]],["/Name",nodes[1]]])
	check(nodes[0].get_theme_constant("separation")==7 and nodes[0].position==Vector2(-1,-2) and nodes[1].get_rect()==Rect2(30,40,120,50) and view.spot_of("Page","/Rows/Row/Name").position==Vector2(36,48),"places")
	check(not nodes[1].visible and nodes[1].horizontal_alignment==HORIZONTAL_ALIGNMENT_RIGHT and nodes[1].get_theme_color("font_color")==Color.GREEN,"text style without showing it")
	for node in nodes+[view]:
		node.free()
