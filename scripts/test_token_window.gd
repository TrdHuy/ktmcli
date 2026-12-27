extends SceneTree
# Bảng Kỳ Trân Các trên khung dựng từ prefab. Bố cục ở đây tự viết, chỉ dùng chung tên node với prefab thật.
# Mọi lần bấm đều là chạm thật qua cửa sổ, và lệnh mua đi hết tới gói gửi máy chủ.
const Tokens = preload("res://src/ui/tokens.gd")
const Frame = preload("res://src/ui/token_window.gd")
const Store = preload("res://src/game/shop.gd")
const Driver = preload("res://src/infra/network/shop.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const WHITE := [1.0,1.0,1.0,1.0]
const LONG := "Vô Hạn Truyền Tống Phù(7 Ngày)"
var failures := 0

func _initialize():
	run.call_deferred()

# Vùng vẽ của client. Cửa sổ 2504×2256 chỉ có 1280×1153 đơn vị vì giao diện co giãn theo cỡ gốc 1280×720.
func view_size() -> Vector2:
	return root.get_visible_rect().size

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR token window: "+label)

static func words(box:Array,wrap:=true) -> Dictionary:
	return {"rect":box,"text":{"value":"mẫu","size":26.0,"color":[0,1,0,1],"align":["left","middle"],"wrap":wrap,"overflow":"show"}}

static func picture(box:Array,extra:={}) -> Dictionary:
	return {"rect":box,"image":{"sprite":"a/off","color":WHITE}}.merged(extra)

static func flow(kind:String,gap) -> Dictionary:
	return {"flow":{"kind":kind,"padding":[0,0,0,0],"gap":gap}}

static func put(tree:Dictionary,path:String,node:Dictionary):
	var parent := tree
	var names := path.split("/")
	for name in names.slice(0,-1):
		var found:Array = parent.children.filter(func(child): return child.name==name)
		if found.is_empty():
			parent.children.append({"name":name,"rect":[0,0,1751,1032],"children":[]})
			found = [parent.children.back()]
		parent = found[0]
	node.name = names[-1]
	node.children = node.get("children",[])
	parent.children.append(node)

static func node_at(tree:Dictionary,path:String) -> Dictionary:
	for name in path.split("/"):
		tree = tree.children.filter(func(child): return child.name==name)[0]
	return tree

# Như prefab thật, các nút không thuộc ToggleGroup nào.
static func plan(without:="") -> Dictionary:
	var tree := {"name":"Root","rect":[0,0,2230,1080],"children":[]}
	put(tree,"Frame",picture([239.5,24,1751,1032]))
	put(tree,Frame.CLOSE,picture([1629,6,100,100],{"button":{}}))
	for key in Frame.SECTIONS:
		put(tree,Frame.SECTIONS[key],picture([38,250+key*170,92,164],{"toggle":{"on":false,
			"swap":{"target":Frame.SECTIONS[key],"off":"a/off","on":"a/on"}}}))
	put(tree,Frame.TOP,{"rect":[179,6,1434,93],"hold":true})
	put(tree,Frame.TAB.get_base_dir(),{"rect":[0,0,0,93]}.merged(flow("row",20.0)))
	put(tree,Frame.TAB,picture([0,14,272,65],{"hidden":true,"toggle":{"on":false,
		"swap":{"target":Frame.TAB,"off":"a/off","on":"a/on"}}}))
	put(tree,Frame.TAB+"/Shop Name Text",words([0,0,272,65]))
	put(tree,Frame.GRID,{"rect":[222,130,1424,727],"hold":true}.merged(flow("grid",[20.0,20.0])))
	put(tree,Frame.ITEM,picture([0,0,460,229],{"hidden":true}))
	put(tree,Frame.BOX,picture([22,20,120,120],{"button":{}}))
	put(tree,Frame.BADGE,{"rect":[-10,-20,130,150],"hidden":true})
	put(tree,Frame.BADGE+"/Background",picture([15,25,100,100]))
	put(tree,Frame.BADGE+"/Limitation Text",words([-52,32,200,50]))
	put(tree,Frame.INFO,{"rect":[173,23.7,273.8,116.8]}.merged(flow("column",5.0)))
	put(tree,Frame.NAME,words([0,21,273.8,33]))
	put(tree,Frame.PRICE,{"rect":[0,59,273.8,35.4]}.merged(flow("row",5.0)))
	put(tree,Frame.PRICE+"/Label",words([0,2,55.9,31.4]))
	put(tree,Frame.PRICE+"/Item Price Text",words([60,2,94,31.4]))
	put(tree,Frame.PRICE+"/Money Icon",picture([160,0,47,35.4]))
	put(tree,Frame.LIMIT,{"rect":[0,79,273.8,35.4],"hidden":true}.merged(flow("row",5.0)))
	put(tree,Frame.LIMIT+"/Label",words([0,2,113,31.4]))
	put(tree,Frame.LIMIT+"/Item Limitation Text",words([118,2,14,31.4]))
	put(tree,Frame.BUY,picture([184,152,250,55],{"button":{}}))
	put(tree,Frame.CLOCK,words([22,152,120,50]))
	for kind in Frame.BALANCES:
		put(tree,Frame.BALANCES[kind],picture([190+(kind-2)*424,910,400,60]))
		put(tree,Frame.BALANCES[kind]+"/Icon",picture([10,11,47,37]))
		put(tree,Frame.BALANCES[kind]+"/Token Text",words([40,11,319,37]))
	for path in [Frame.PREV,Frame.NEXT]:
		put(tree,path,picture([1050 if path==Frame.PREV else 1280,890,100,100],{"button":{"disabled":true}}))
		put(tree,path+"/Background",picture([26,28,48,44]))
	put(tree,Frame.PAGE,words([1150,918,128,43]))
	put(tree,Frame.PACKS,{"rect":[0,0,1751,1032]})
	put(tree,Frame.PACK_LIST,{"rect":[184,114,1498,762],"hold":true})
	put(tree,Frame.PACK.get_base_dir(),{"rect":[0,0,1498,0]}.merged(flow("grid",[59.0,59.0])))
	put(tree,Frame.PACK,picture([0,0,460,350],{"hidden":true,"button":{}}))
	for i in 5:
		put(tree,Frame.PACK+Frame.PACK_PARTS[i],picture([0,60*i,100,50]) if i in [1,2] else words([0,60*i,460,50]))
	if without:
		var above := node_at(tree,without.get_base_dir())
		above.children = above.children.filter(func(child): return child.name!=without.get_file())
	var sprites := {"a/off":[0,0,8,8],"a/on":[8,0,8,8]}
	for pair in Frame.ARROWS.values():
		sprites[pair[0]] = [0,0,8,8]
		sprites[pair[1]] = [8,0,8,8]
	return {"canvas":Vector2(2230,1080),"root":tree,"sprites":sprites,"font":null,
		"sheet":ImageTexture.create_from_image(Image.create(16,8,false,Image.FORMAT_RGBA8))}

func opened(layout:Dictionary) -> Control:
	var ui := Tokens.new()
	root.add_child(ui)
	ui.show()
	ui.dress(layout)
	ui.layout(view_size())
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

# Mười một món ở cửa hàng đầu để có hai trang. Món 3 không có trong bảng vật phẩm.
static func source() -> Dictionary:
	var rows := [{1:1,2:80,9:10080,12:400,13:-1,14:0},{1:2,2:81,12:300,13:0,14:5},{1:3,2:888,12:1,13:-1},
		{1:4,2:82,12:1500,13:1,14:7},{1:5,2:83,12:250,13:2,14:9},{1:6,2:82,12:1,13:3}]
	for i in 5:
		rows.append({1:7+i,2:82,12:10+i,13:-1})
	return {1:[{1:"Khuyến Mại",2:30,3:rows,4:2,5:40},{1:"Trống",2:31,4:2}],2:[{1:"Khóa",2:32,3:[{1:50,2:82,12:3,13:-1}],4:3}],
		3:[{1:"pack.a",2:"Gói Một",3:"Tặng thêm",4:"icon_goi_2",5:true,6:101000},{1:"pack.b",2:"Gói Hai",6:50000}]}

const LIMITED := "Vé ưu đãi: Giảm 20% khi mua Lệnh bài chúc phúc"
const ITEMS := {"80":{"Name":LONG,"Price":500},"81":{"Name":"Càn Khôn Phù (10)","Price":300},"82":{"Name":"Đá","Price":2000},"83":{"Name":LIMITED,"Price":500},"888":{}}

static func catalog(driver) -> Dictionary:
	driver.receive(50043,Proto.encode("token_shop",source()),{})
	var goods := ITEMS.duplicate()
	goods.erase("888")
	return Store.catalog(driver.take_catalog(),goods,[0,0,1000,10],[])

func run():
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2504,2256),Vector2i(2316,904),Vector2i(2230,1080)]:
		root.size = size
		await process_frame
		old_pack()
		await shelves()
		await packages()
		await numbers()
	if failures==0:
		print("PASS token window: old packs, full names, durations, prices, limits, pages, shops, sections, purchase and packages")
	quit(failures)

func old_pack():
	for layout in [{},plan(Frame.BUY),plan(Frame.NAME),plan(Frame.PAGE),plan(Frame.PACK),plan(Frame.SECTIONS[2]),plan(Frame.BALANCES[3]+"/Icon")]:
		var ui = opened(layout)
		check(ui.window==null,"incomplete layout keeps the old panel")
		ui.open(catalog(Driver.new()),{})
		var card:Control = ui.offers.get_child(0)
		var title:Label = card.get_child(1)
		check(title.text==LONG and title.text_overrun_behavior==TextServer.OVERRUN_NO_TRIMMING,"old panel keeps the whole name")
		check(card.get_child(0).entry.duration=="6d","old panel shows the lifetime %s"%card.get_child(0).entry.get("duration"))
		check(ui.offers.item_count==9 and ui.scroll.visible and ui.tabs.visible,"old panel")
		ui.free()

func offers(ui) -> Array:
	return ui.window.stamped.get(ui.window.at(Frame.GRID),[])

# Nút nào đang hiện hình bật.
func lit(window,paths:Array) -> Array:
	return paths.map(func(path): return window.at(path).texture.region==window.sprite("a/on").region)

func part(ui,row:String,template:String) -> Control:
	return ui.window.at(Frame.inside(row,template))

func shelves():
	var ui = opened(plan())
	var window = ui.window
	var driver := Driver.new()
	var sheet := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	ui.open(catalog(driver),{"token_Icon_Gold":sheet,"token_Icon_GoldKhoa":sheet})
	check(window!=null and window.is_visible_in_tree() and ui.plain.all(func(node): return not node.visible),"old controls are hidden")
	ui.purse.wallet(["Bạc khóa  1","Bạc  2","Đồng  1000","Đồng khóa  10"],{"token_Icon_Gold":sheet})
	check(window.at(Frame.BALANCES[2]+"/Token Text").text=="1000" and window.at(Frame.BALANCES[3]+"/Token Text").text=="10","balances")
	await process_frame
	var rows := offers(ui)
	check(rows.size()==8 and window.at(Frame.PAGE).text=="1/2","first page skips the unknown item: %d, %s"%[rows.size(),window.at(Frame.PAGE).text])
	# Tên đủ, nằm trọn trong thẻ, không đè lên giá.
	for row in rows:
		var name:Label = part(ui,row,Frame.NAME)
		var price:Control = part(ui,row,Frame.PRICE)
		check(name.get_visible_line_count()>=name.get_line_count() and name.position.y+name.get_minimum_size().y<=price.position.y+1,"name above the price: "+name.text)
		check(name.position.x+name.size.x<=window.specs[Frame.INFO].rect[2]+0.5,"name inside the card")
		check(window.at(Frame.GRID).get_global_rect().grow(1).encloses(window.at(row).get_global_rect()),"card inside the grid")
		check(Rect2(Vector2.ZERO,view_size()).grow(1).encloses(window.at(row).get_global_rect()),"card inside the screen")
	check(part(ui,rows[0],Frame.NAME).text==LONG and part(ui,rows[1],Frame.NAME).text=="Càn Khôn Phù (10)","whole names")
	check(part(ui,rows[0],Frame.BOX).get_children().any(func(node): return node is Frame.Cell and node.entry.duration=="6d"),"lifetime on the picture")
	check(part(ui,rows[1],Frame.BOX).get_children().any(func(node): return node is Frame.Cell and node.entry.duration==""),"no lifetime for a permanent item")
	check(part(ui,rows[0],Frame.PRICE+"/Item Price Text").get_parsed_text().begins_with("400"),"price")
	check(not part(ui,rows[0],Frame.BADGE).visible and not part(ui,rows[0],Frame.LIMIT).visible and not part(ui,rows[0],Frame.CLOCK).visible,"no limit")
	for step in [[1,"Ngày","5"],[2,"Tuần","7"],[3,"Số lượng","9"]]:
		check(part(ui,rows[step[0]],Frame.BADGE+"/Limitation Text").text==step[1] and part(ui,rows[step[0]],Frame.LIMIT+"/Item Limitation Text").text==step[2] \
			and part(ui,rows[step[0]],Frame.LIMIT).visible,"limit "+step[1])
	check(part(ui,rows[4],Frame.CLOCK).visible and not part(ui,rows[4],Frame.LIMIT).visible,"timed offer")
	var limited:Label = part(ui,rows[3],Frame.NAME)
	check(limited.text==LIMITED and limited.get_theme_font_size("font_size")>=0.75*window.letter_size(window.specs[Frame.NAME].text),"a long name above a limit stays readable: %d"%limited.get_theme_font_size("font_size"))
	check(limited.get_global_rect().position.y>=window.at(rows[3]).get_global_rect().position.y,"a long name stays inside the card")
	# Mọi độ dài tên, kể cả vừa khít một dòng: dòng cuối không nằm sau giá.
	var path:String = Frame.inside(rows[3],Frame.NAME)
	for length in range(8,60):
		window.write(path,(LIMITED+" (sơ) thêm vài chữ").left(length))
		window.stack(Frame.inside(rows[3],Frame.INFO),window.specs[Frame.INFO].rect[1]-Frame.CARD_EDGE)
		check(limited.position.y+limited.get_line_count()*limited.get_line_height()<=part(ui,rows[3],Frame.PRICE).position.y+1,"every line of the name is above the price: %s"%limited.text)
	window.write(path,LIMITED)
	window.stack(Frame.inside(rows[3],Frame.INFO),window.specs[Frame.INFO].rect[1]-Frame.CARD_EDGE)
	var tag:Control = part(ui,rows[1],Frame.BADGE+"/Limitation Text")
	var strip:Control = part(ui,rows[1],Frame.BADGE+"/Background")
	var middle:Vector2 = tag.get_global_transform()*(tag.size/2)
	check(strip.get_global_rect().has_point(middle),"the limit label sits on its strip")
	# Xem chi tiết, rồi mua: một cái giá 400, tới đúng gói gửi máy chủ.
	ui.events.clear()
	await tap(part(ui,rows[0],Frame.BOX))
	check(ui.events.size()==1 and ui.events[0].op=="inspect_item" and ui.events[0].row[2]==80,"tap the picture for details")
	ui.events.clear()
	await tap(window.press(Frame.inside(rows[0],Frame.BUY)))
	check(ui.order.visible and ui.item.id==1 and "400" in ui.total.text,"buy opens the confirmation")
	await tap(window.press(Frame.NEXT))
	check(ui.page==0,"the confirmation blocks the shop behind it")
	await tap(ui.purchase)
	check(ui.events.size()==1 and driver.request(ui.events[0],3)==[128,"3:1:1:30:-1"] and not ui.order.visible,"purchase packet %s"%[ui.events])
	# Món sau chỗ trống vẫn mua đúng món.
	ui.events.clear()
	await tap(window.press(Frame.inside(rows[2],Frame.BUY)))
	check(ui.item.id==4,"the card after the unknown item buys itself")
	ui.order.hide()
	await tap(window.press(Frame.PREV))
	check(ui.page==0,"no page before the first")
	await tap(window.press(Frame.NEXT))
	check(ui.page==1 and offers(ui).size()==2 and window.at(Frame.PAGE).text=="2/2" and window.press(Frame.NEXT).disabled,"second page")
	await tap(window.press(Frame.inside(offers(ui)[1],Frame.BUY)))
	check(ui.item.id==11,"item on the second page")
	ui.order.hide()
	var tabs:Array = window.stamped[window.shops]
	check(tabs.map(func(tab): return window.at(tab+"/Shop Name Text").text)==["Khuyến Mại","Trống"],"shop names")
	await tap(window.press(tabs[1]))
	check(ui.tabs.selected==1 and offers(ui).is_empty() and window.press(tabs[1]).button_pressed and not window.press(tabs[0]).button_pressed,"empty shop")
	check(lit(window,tabs)==[false,true],"only the open shop is lit")
	await tap(window.press(tabs[0]))
	check(offers(ui).size()==8 and ui.page==0 and lit(window,tabs)==[true,false],"back to the first shop")
	await tap(window.press(tabs[0]))
	check(lit(window,tabs)==[true,false],"tapping the open shop keeps it lit")
	await tap(window.press(Frame.SECTIONS[2]))
	check(ui.section==2 and offers(ui).size()==1 and lit(window,Frame.SECTIONS.values())==[false,true,false],"bound tokens")
	ui.events.clear()
	await tap(window.press(Frame.CLOSE))
	check(not ui.panel.visible and ui.events==[{"op":"shop","action":"close_catalog"}] and offers(ui).is_empty(),"close %s"%[ui.events])
	ui.open(catalog(Driver.new()),{})
	check(ui.panel.visible and ui.section==1 and offers(ui).size()==8 and window.press(Frame.SECTIONS[1]).button_pressed,"open again")
	ui.free()

func packages():
	var ui = opened(plan())
	var window = ui.window
	var driver := Driver.new()
	ui.open(catalog(driver),{})
	await tap(window.press(Frame.SECTIONS[3]))
	check(window.at(Frame.PACKS).visible and not window.at(Frame.SHOP).visible,"packages replace the shop")
	var rows:Array = window.stamped[window.packs]
	check(rows.map(func(row): return window.at(row+Frame.PACK_PARTS[4]).text)==["101.000 đ","50.000 đ"],"package prices")
	check(rows.map(func(row): return window.at(row+Frame.PACK_PARTS[1]).visible)==[true,false],"recommended package")
	ui.events.clear()
	await tap(window.press(rows[1]))
	check(ui.events.size()==1 and driver.request(ui.events[0],3)==[50200,"2024:pack.b"],"package request %s"%[ui.events])
	ui.free()

# Gói nạp lấy nguyên chữ của TokenShop.xml trên máy chủ: gói trong ảnh báo lỗi và gói có số dài nhất.
const PACKS := [["10000 Đồng","Nạp lần đầu tặng thêm 1 vạn đồng khóa",100000],
	["20000000 Đồng","Nạp lần đầu tặng thêm 2000 vạn Đồng khóa",200000000]]
const DEAR := 2147483647

# Mọi số tiền, số quà trong bảng cũ và khung mới đều hiện hết, kể cả số lớn nhất.
func numbers():
	for layout in [{},plan()]:
		var ui = opened(layout)
		var where := "%s, %s"%["new" if ui.window else "old",view_size()]
		var driver := Driver.new()
		var packs := PACKS.map(func(row): return {1:"p",2:row[0],3:row[1],4:"icon_goi_1",5:true,6:row[2]})
		var dear := [{1:1,2:83,9:10080,12:DEAR,13:2,14:DEAR}]
		driver.receive(50043,Proto.encode("token_shop",{1:[{1:"Đắt",2:30,3:dear,4:2,5:1}],2:[],3:packs}),{})
		var sheet := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
		ui.open(Store.catalog(driver.take_catalog(),ITEMS,[0,0,DEAR,DEAR],[]),{"token_Icon_Gold":sheet,"token_Icon_GoldKhoa":sheet})
		ui.purse.wallet(["","","Đồng  21 Ức 4748 Vạn 3647","Đồng khóa  21 Ức 4748 Vạn 3647"],{"token_Icon_Gold":sheet,"token_Icon_GoldKhoa":sheet})
		await process_frame
		var cards := texts(ui.window.at(offers(ui)[0]) if ui.window else ui.offers.get_child(0))
		for node in cards+texts(ui.purse if not ui.window else ui.window.at(Frame.BALANCES[2]))+texts(ui.window.at(Frame.BALANCES[3]) if ui.window else ui.purse):
			whole(node,where)
		check(cards.any(func(node): return "21 Ức 4748 Vạn 3647" in letters(node)),"the price is drawn, "+where)
		ui.select(0)
		await process_frame
		for node in [ui.unit,ui.total]:
			whole(node,where)
		ui.change(3)
		await process_frame
		for i in PACKS.size():
			var shown := texts(ui.window.at(ui.window.stamped[ui.window.packs][i]) if ui.window else ui.offers.get_child(i))
			var said:String = "\n".join(shown.map(letters))
			check(PACKS[i][0] in said and PACKS[i][1] in said and ui.catalog[3][i].amount in said,"package texts: %s, %s"%[said,where])
			for node in shown:
				whole(node,where)
		ui.free()

func texts(node:Node) -> Array:
	var found := node.find_children("*","Label",true,false)+node.find_children("*","RichTextLabel",true,false)
	return found.filter(func(item): return item.is_visible_in_tree() and letters(item)!="")

func letters(node:Control) -> String:
	return node.get_parsed_text() if node is RichTextLabel else node.text

# Chữ nằm trọn trong ô của nó: không cắt ngang, không sót dòng.
func whole(node:Control,where:String):
	var said := "%s, %s"%[letters(node),where]
	if node is RichTextLabel:
		check(node.get_content_width()<=node.size.x+1 and node.get_line_count()==1,"a price on one whole line: "+said)
		return
	var font := node.get_theme_font("font")
	var points := node.get_theme_font_size("font_size")
	check(node.text_overrun_behavior==TextServer.OVERRUN_NO_TRIMMING and node.get_visible_line_count()>=node.get_line_count(),"no line is dropped: "+said)
	if node.autowrap_mode==TextServer.AUTOWRAP_OFF:
		check(font.get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x<=node.size.x+1,"a line is as wide as its box: "+said)
