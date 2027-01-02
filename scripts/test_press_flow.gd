extends "test_confirm_flow.gd"

# Các luồng bấm nút gửi thẳng, tiếp theo test_confirm_flow: thăng cấp trang bị, cường hóa, khắc ấn, luyện hóa, tách,
# chế tạo, nộp vật phẩm, chức vụ và tôn chỉ của bang, tên gian hàng, bản đồ thế giới, phúc lợi, hảo hữu.
# Cùng cách so: nút thật trên hai client, tới tận gói tin.

const GEAR := 900
const RECIPE := 901
const PRODUCT := 902
const SEAL := 903
const CLOAK := 904
const SOUL := 506
const HERB := 905

func tiny() -> Dictionary:
	var data := super()
	var items:Dictionary = data.items
	var add := func(id:int,name:String,fields:Dictionary):
		items[str(id)] = items[str(ITEM)].merged({"ItemID":id,"Name":name}.merged(fields),true)
	add.call(GEAR,"Áo",{"Genre":2,"DetailType":6,"IsEquip":true,"IsMedicine":false,"Level":1})
	add.call(RECIPE,"Luyện hóa đồ",{"Genre":18,"DetailType":0})
	add.call(PRODUCT,"Áo mới",{"Genre":2,"DetailType":6,"IsEquip":true,"IsMedicine":false,"Level":2})
	add.call(SEAL,"Ngũ Hành Ấn",{"Genre":1,"DetailType":16,"IsEquip":true,"IsMedicine":false})
	add.call(CLOAK,"Phi Phong",{"Genre":1,"DetailType":17,"IsEquip":true,"IsMedicine":false,"MakeCost":5000,"Level":8})
	add.call(SOUL,"Ngũ Hành Hồn Thạch",{"Genre":18,"DetailType":2})
	add.call(HERB,"Thảo dược",{})
	data.upgrades.recipes = [{"SourceEquipID":GEAR,"RecipeItemID":RECIPE,"ProductEquipID":PRODUCT,"Fee":10}]
	data.upgrades.levels = {"1":{"UpgardeExp":20},"2":{"UpgardeExp":20},"3":{"UpgardeExp":0}}
	data.upgrades.values.List_Enhance_Value = [{"EnhanceTimes":1,"Value":1000},{"EnhanceTimes":2,"Value":1000}]
	data.upgrades.values.List_Equip_Type_Rate = [{"EquipType":6,"Value":100}]
	var recipe := {"ID":31,"Belong":1,"Kind":4,"SkillLevel":2,"MakeTime":36,"Cost":7,"ExpGain":80,
		"ListProduceOut":[{"ItemTemplateID":ITEM,"Rate":100}],"ListStuffRequest":[{"ItemTemplateID":HERB,"Number":2}]}
	data.tables.trades = {"TotalSkill":[{"Gene":1,"Belong":1,"Name":"Nghề"}],"TotalRecipe":[recipe],
		"TotalRecipeDesc":[{"KindId":4,"Name":"Thuốc"}],"TotalExp":[{"Level":5,"Exp":900}]}
	var place := {"MapCode":NEXT_MAP,"IconPosX":500,"IconPosY":400,"IconName":"icon","Type":1}
	data.tables.atlas = {"WorldMap":{"ImageFileName":"world","Areas":[],"Places":[place]},"Areas":[]}
	data.tables.cross = {"Maps":[{"IconPosX":300,"IconPosY":300,"MapName":"Liên server","IconName":"icon","Type":1,"NPCMapCode":NEXT_MAP,"NPCID":9}]}
	data.tables.colonies = {"35":{"PosX":600,"PosY":500,"MapFightID":NEXT_MAP,"Type":"village","Star":1}}
	data.travel = {"groups":{},"sets":[[[35,NEXT_MAP,-1,-1,0,0,1]]],"items":{str(ITEM):[0]},"common":[]}
	data.world = {"icon":data.textures.values()[0]}
	return data

func role(map_id:int) -> Dictionary:
	var row := super(map_id)
	row[22] = 100
	row[23] = 100
	row[27].append_array([good(830,GEAR,7).merged({4:1},true),good(831,RECIPE,8),good(832,SEAL,9),good(833,SOUL,10,3),good(834,CLOAK,11),good(835,HERB,12,9),
		good(836,GEAR,13).merged({4:1},true)])
	return row

func groups() -> Dictionary:
	return {"trang-bi":check_upgrade,"huyen-tinh":check_split,"che-tao":check_craft,"nop":check_submit,"chuc-vu":check_ranks,
		"ten-gian":check_stall_name,"the-gioi":check_world,"phuc-loi":check_welfare,"hao-huu":check_friends}

func open_window(name:String,args:=[]):
	await tidy()
	await once({"windows":[{"open":true,"name":name,"args":args}]})
	await run(3)

# Đặt một món từ túi của bảng lên, qua thẻ món.
func put(find:Callable):
	await push("món",find)
	await push("đặt lên",action("Đặt lên"))

func check_upgrade():
	for row in [["level_up","UIEquipLevelUp",[830,831,810],"thăng cấp trang bị",50137,830],["enhance","UIEnhance",[830,810],"cường hóa",50047,830],
			["signet","UISignetEnhance",[832,833],"khắc ấn",50075,832]]:
		await open_window(row[1])
		label = row[3]
		var panel := func(view): return view.get(row[0])
		for db in row[2]:
			await put(func(view): return forge_cell(panel.call(view),db))
		if row[0]=="level_up":
			await refused(row[0],836)
			await hide_item()
		# Tháo ra rồi đặt lại món cuối.
		await push("ô món cuối",func(view): return panel.call(view).slots.get_child(0))
		await push("tháo xuống",action("Tháo xuống"))
		check(views.all(func(view): return not panel.call(view).slots.get_child(0).get_meta("item",{})),"tháo món xuống")
		await put(func(view): return forge_cell(panel.call(view),row[2].back()))
		await direct(row[3]+": gửi",func(view): return panel.call(view).submit,[["forge",{"command":row[4],"item":row[5]}]])
		await direct(row[3]+": đóng",func(view): return panel.call(view).close,[])
		check(views.all(func(view): return not panel.call(view).visible),"bảng đóng")

func check_split():
	for row in [["luyện hóa","UIEquipRefineToFS",[],834,50138],["tách Huyền Tinh từ trang bị","UISplitEquipCrystalStones",[1,80],820,50049],
			["tách Huyền Tinh","UISplitCrystalStone",[1,80],811,50049]]:
		await open_window(row[1],row[2])
		await put(func(view): return slot_of(view.crystals,row[3]))
		await push("món đã đặt",func(view): return view.crystals.slots[0])
		await push("tháo xuống",func(view): return view.item_details.actions.get_child(0))
		check(views.all(func(view): return not view.crystals.state.slots),"tháo món xuống")
		await put(func(view): return slot_of(view.crystals,row[3]))
		await direct(row[0]+": gửi",func(view): return view.crystals.submit,[["forge",{"command":row[4],"item":row[3]}]])
		await direct(row[0]+": đóng",func(view): return view.crystals.close,[])

func check_craft():
	await push("Chế tạo",func(view): return view.crafting.launch)
	await run(3)
	var fresh = views[1].crafting
	check(fresh.list.lines[0].node.button_pressed and not fresh.once.disabled and fresh.materials.get_child_count()==1,"mở bảng là có món chọn sẵn, chế được")
	# Danh sách xổ xuống của Godot mở cửa sổ riêng, nên chọn mục thẳng trên nút.
	# Bảng cũ chọn từng ô nghề, loại, cấp; bảng mới lọc trong danh sách (KiemTheMobile#492).
	for pair in [[1,1],[2,4],[3,2]]:
		var menu:OptionButton = views[0].crafting.menus[pair[0]]
		menu.select(menu.get_item_index(pair[1]))
		menu.item_selected.emit(menu.selected)
		await run(3)
	fresh.kinds.select(1)
	fresh.kinds.item_selected.emit(1)
	check(fresh.list.rows.size()==1,"lọc theo loại")
	await push("công thức",func(view): return view.crafting.list.lines[0].node if view==views[1] else view.crafting.recipes.get_child(0))
	await direct("chế tạo: chế",func(view): return view.crafting.once,[["craft",{"id":31,"profession":1}]])
	send(Frames.frame(50058,PackedByteArray()))
	send(Frames.frame(50059,"1:5:100"))
	await run(5)
	await direct("chế tạo: chế tất cả",func(view): return view.crafting.all,[["craft",{"id":31,"profession":1}]])
	await direct("chế tạo: dừng",func(view): return view.crafting.stop,[])
	send(Frames.frame(50059,"1:5:100"))
	await run(5)
	await direct("chế tạo: đóng",func(view): return view.crafting.close,[])
	check(views.all(func(view): return not view.crafting.panel.visible),"bảng đóng")

func check_submit():
	var open := func(code:int):
		await tidy()
		if code==50078:
			await serve(code,"g2_c_input_items",{1:"Nộp",2:"Đặt vật phẩm",3:"Ghi chú",4:"the"})
		else:
			await serve(code,"g2_c_input_equip_and_materials",{1:"Nộp",2:"Đặt trang bị",3:"Ghi chú",4:true,5:"the"})
		await run(2)
	await open.call(50078)
	await put(func(view): return slot_of(view.submission.cells,801))
	await push("món đã đặt",func(view): return view.submission.placed.get_child(0))
	await push("tháo xuống",action("Tháo xuống"))
	check(views.all(func(view): return view.submission.placed.get_child(0).entry.is_empty()),"tháo món xuống")
	await direct("nộp vật phẩm: đóng",func(view): return view.submission.close,[])
	await open.call(50078)
	await put(func(view): return slot_of(view.submission.cells,801))
	await direct("nộp vật phẩm: gửi",func(view): return view.submission.send,[["submission",{"command":50078,"tag":"the"}]])
	await open.call(50079)
	for db in [830,810]:
		await put(func(view): return slot_of(view.submission.cells,db))
	await direct("nộp trang bị và nguyên liệu: gửi",func(view): return view.submission.send,[["submission",{"command":50079,"tag":"the"}]])

func check_ranks():
	own({6:24,38:1,39:1,7:5000})
	var people := {1:[{1:9,2:"Tộc",3:"QA",4:5}],2:[{1:18,2:"Bình",3:1,4:0,5:40,6:1,7:1,8:0,9:"Tộc",10:1,11:1}],3:1,4:1}
	var pick := func():
		await tidy()
		send(Frames.frame(50102,body_of("guild_member_data",people)))
		await run(2)
		await push("thành viên",func(view): return member_row(view))
	await pick.call()
	await direct("bang: kết bạn từ danh sách",func(view): return captioned(view.guild.list.options,"Kết bạn"),[["guild",{"action":"ask","id":18}]])
	for given in [2,3]:
		await pick.call()
		await push("đổi chức vụ",func(view): return view.guild.list.change)
		both(func(_feed,view): view.guild.list.ranks.select(view.guild.list.ranks.get_item_index(given)))
		await direct("bang: bổ nhiệm chức %d"%given,func(view): return view.guild.list.confirm,[["guild",{"action":"rank","id":18,"rank":given}]])
	await pick.call()
	await push("đổi chức vụ",func(view): return view.guild.list.change)
	await direct("bang: bổ nhiệm, đóng",func(view): return captioned(view.guild.list.picker,"Đóng"),[])
	await tidy()
	await serve(50101,"guild_infomation",{1:24,2:"Bang",3:1,4:2,5:0,6:0,7:900,8:65,9:0,10:15,11:"Tôn chỉ",12:"QA"})
	await push("tôn chỉ",func(view): return captioned(view.guild.tools,"Tôn chỉ"))
	both(func(_feed,view): view.guild.value.text = "Đoàn kết")
	await direct("bang: tôn chỉ",func(view): return view.guild.send,[["guild",{"action":"slogan","title":"Đoàn kết"}]])

func member_row(view):
	for button in view.guild.list.players.find_children("*","Button",true,false):
		if showing(button):
			return button
	return null

func check_stall_name():
	var open := func():
		await tidy()
		await serve(176,"stall_data",{1:0,2:ME,3:"QA",4:"",5:[],6:{}})
		send(Frames.frame(175,"1:%d:1"%ME))
		await run(3)
		check(views.all(func(view): return view.stalls.visible and view.stalls.naming),"bảng đặt tên mở")
	await open.call()
	await direct("gian hàng: tên trống",func(view): return view.stalls.accept,[])
	check(views.all(func(view): return view.stalls.visible),"tên trống thì bảng còn mở")
	both(func(_feed,view): view.stalls.name_input.text = "Tạp Hóa")
	await direct("gian hàng: đặt tên",func(view): return view.stalls.accept,[["stall",{"action":6,"text":"Tạp Hóa"}]])
	await open.call()
	await direct("gian hàng: thôi đặt tên",func(view): return view.stalls.cancel,[["stall",{"action":3}]])

func touch_spot(name:String,find:Callable,wanted:Array):
	label = name
	await ready()
	mark()
	var map = views[1].local_map.world_map
	var spot = find.call(map)
	check(showing(map) and spot!=null,"thấy điểm trên bản đồ")
	if spot==null:
		return
	var point:Vector2 = map.get_global_transform_with_canvas()*map.project(spot.point)
	await tap(point,4)
	result(wanted)

func check_world():
	var spot := func(map): return map.spots[0] if map.spots else null
	var open := func():
		await tidy()
		for field in [old.game,now.game.field]:
			field.trip.stop()
		await tap_radar()
		await push("Thế giới",func(view): return view.local_map.toggle)
		await run(8)
	var goal := {"goal":NEXT_MAP,"item":ITEM}
	await open.call()
	await touch_spot("bản đồ thế giới: đi tới",spot,[["travel",goal]])
	await open.call()
	await push("Liên server",func(view): return view.local_map.world_map.cross)
	await touch_spot("bản đồ liên server: tìm người dẫn đường",spot,[["travel",goal]])
	await open.call()
	await direct("bản đồ lãnh thổ: hỏi chủ",func(view): return view.local_map.world_map.land,[["territories",{}]])
	await touch_spot("bản đồ lãnh thổ: chọn thôn",spot,[])
	await direct("bản đồ lãnh thổ: thôi",func(view): return view.local_map.world_map.close_detail,[])
	await touch_spot("bản đồ lãnh thổ: chọn lại",spot,[])
	await direct("bản đồ lãnh thổ: đi đến",func(view): return view.local_map.world_map.travel,[["travel",goal]])
	for field in [old.game,now.game.field]:
		field.trip.stop()

func check_welfare():
	await direct("phúc lợi: mở",func(view): return view.top_functions.buttons[3],[["welfare",{"action":"open","kind":637}]])
	var gifts := "%d,1"%ITEM
	var prizes := [{1:ITEM,2:1,3:100}]
	var month := []
	for i in 30:
		month.append({1:i+1,2:gifts})
	var tabs := [[541,"every_day_on_line_event",{2:true,3:[{1:1,2:300,3:prizes}],4:400,5:0},"542"],
		[543,"seven_days_login",{1:[{1:prizes,2:1,3:1},{1:prizes,2:2,3:2}],3:true,4:2,5:0},"544"],
		[553,"total_day_login_series",{1:[{1:1,2:3,3:gifts}],3:true,4:3},"554"],[634,"level_up_gift_config",{1:[{1:1,2:3,3:gifts}]},"635"]]
	send(Frames.frame(637,body_of("rechage_acitivty",{3:{1:[{1:ITEM,2:1}],4:"1:0"},4:{1:[{1:5,2:10,3:gifts}],2:"1:10"},
		2:{1:[{1:6,2:10,3:gifts}],2:"1:10"},1:{1:[{1:7,2:10,3:gifts}],2:"1:10"}})))
	await run(3)
	for activity in [1,27,38,39]:
		await push("mục nạp %d"%activity,func(view): return view.welfare.recharge.buttons[activity])
		await direct("phúc lợi nạp %d: nhận"%activity,func(view): return view.welfare.bonus_pages[activity].cards[0].claim,
			[["welfare",{"action":"claim","kind":637,"activity":activity}]])
		await push("quay lại",func(view): return view.welfare.bonus_back)
	for row in tabs:
		label = "phúc lợi %d"%row[0]
		await direct("phúc lợi %d: mở"%row[0],func(view): return view.welfare.tabs[row[0]],[["welfare",{"action":"open","kind":row[0]}]])
		send(Frames.frame(row[0],body_of(row[1],row[2])))
		await run(3)
		await direct("phúc lợi %d: nhận"%row[0],func(view): return view.welfare.claim if row[0] in [541,543] else view.welfare.milestones.cards[0].claim,
			[["welfare",{"action":"claim","kind":row[0]}]])
	await direct("thẻ tháng: mở",func(view): return view.welfare.tabs[850],[["welfare",{"action":"open","kind":850}]])
	send(Frames.frame(850,body_of("yue_ka_data",{1:false,2:0,3:"",4:0,5:{1:month},6:100,7:"Mua"})))
	await run(3)
	await direct("thẻ tháng: mua",func(view): return view.welfare.buy,[["welfare",{"action":"buy","kind":850}]])
	send(Frames.frame(850,body_of("yue_ka_data",{1:true,2:1,3:"0",4:30,5:{1:month},6:100,7:"Mua"})))
	await run(3)
	await push("ngày 1",func(view): return view.welfare.monthly.cells[0].box)
	await direct("thẻ tháng: nhận",func(view): return view.welfare.claims[850],[["welfare",{"action":"claim","kind":850,"id":1}]])
	await direct("phúc lợi: đóng",func(view): return view.welfare.close,[["welfare",{"action":"close"}]])

func check_friends():
	var people := PackedByteArray()
	Proto.append_value(people,1,"bytes",body_of("friend_data",{1:71,2:18,3:"Bình",4:1,5:1,6:40,7:0,8:0,9:0,10:0,11:1,12:0,13:0,14:0}))
	await direct("hảo hữu: mở",func(view): return view.friends.launch,[["friends",{"action":"list"}]])
	send(Frames.frame(142,people))
	await run(3)
	for name in ["Thông tin","Xóa"]:
		await push("hảo hữu",func(view): return view.friends.lines.get_child(0).get_child(0))
		await direct("hảo hữu: "+name.to_lower(),func(view): return captioned(view.friends.popup,name),
			[["friends",{"action":"remove","db":71}]] if name=="Xóa" else [["people",{"action":"info","role":18}]])
		both(func(_feed,view): view.people.panel.hide())
	both(func(_feed,view): view.friends.panel.hide())
