extends RefCounted

static func run(root,model,view,stars):
	var details = model.new()
	details.setup({"levels":{},"modifiers":[],"values":{"Magic_Combine_Def":{"MagicSourceDef":[],"MagicDescDef":[]},
		"List_Equip_Random_Pos":[],"List_Equip_Type_Rate":[{"EquipType":6,"Value":100}],"List_Equip_Level":[{"Level":1,"Value":100}],
		"List_StarLevelStruct":[{"StarLevel":7.0,"NameColor":"purple"}],"List_Enhance_Value":[],
		"List_Equip_StarLevel":[{"EQUIP_DETAIL_TYPE":6,"EQUIP_LEVEL_1":20000,"STAR_LEVEL":7.0}]}})
	var items := {"1":{"Name":"Charm","Price":99,"IsEquip":true,"DetailType":6,"ItemValue":32100,"Level":1,
		"BindType":1,"MakeCost":0,"IconBundleDir":"x","Icon":"y","ListReqProp":[{"ReqPropType":5,"ReqPropValue":9}],
		"ListBasicProp":[{"Index":1,"BasicPropType":"hit","BasicPropPA1Min":7,"BasicPropPA2Min":0,"BasicPropPA3Min":0}]},
		"2":{"Name":"Drink","Price":17,"IsEquip":false,"BindType":1,"IconBundleDir":"x","Icon":"z","Intro":"<color=gold>Item<color><enter>Line"}}
	var row := {1:14,2:1,3:-1,4:2,8:"set",10:1,12:27,13:4,14:{3:"Creator"}}
	var worn := {6:{1:22,2:1,3:6,4:0,10:0,12:90,13:3}}
	var context := {"generated":{14:{1:1,2:[2,-1,-1]}}}
	var symbols := {"names":{"hit":{"Description":"Hit: {0}"}}}
	var buttons := [{"label":"Pick","intent":{"op":"pick","id":14}}]
	var result:Dictionary = details.details(row,worn,items,symbols,context,{},buttons)
	assert(result.main.name=="Charm +2" and result.main.color==Color("d82efa"))
	assert(result.main.units==7 and result.main.quality=="purple")
	assert(result.main.lines[0][0]=="Tài phú: 3.2100")
	assert(result.main.lines[-1][0]=="Hit: +9" and result.other.lines[-1][0]=="Hit: +7")
	assert(result.main.price=="Giá bán: 49 Bạc khóa" and result.main.author=="Creator")
	assert(result.other.name=="Charm - Chưa cường hóa" and result.other.price=="Giá bán: 49 Bạc")
	assert(details.details(worn[6],worn,items,symbols).other.is_empty())
	assert(details.details({2:3},worn,items,symbols).is_empty())
	var panel = view.new()
	root.add_child(panel)
	panel.display(result,{},{})
	assert(panel.cards[1].box.visible and panel.cards[0].stars.half and panel.cards[0].stars.full==3)
	panel.actions.get_child(0).pressed.emit()
	assert(not panel.visible and panel.events.pop_front()==buttons[0].intent)
	var shop := {"currency":2,"listing":{12:77}}
	var other:Dictionary = details.details({2:2},worn,items,symbols,{},shop)
	panel.display(other,{},{})
	assert(other.main.price=="Giá mua: 77 Đồng")
	assert(other.main.lines[-1][0]=="Item\nLine" and not panel.cards[1].box.visible)
	assert(not panel.cards[0].stars.visible and panel.actions.get_child_count()==0)
	shop.listing[10] = 11
	assert(details.details({2:2},worn,items,symbols,{},shop).main.price=="Giá mua: 11 Bang cống")
	assert(details.lifetime(3600000)=="dưới 1 giờ" and details.lifetime(86400000)=="1 ngày")
	assert(details.scale_roll({"MA1Min":10,"MA1Max":20},{"MA1Min":20,"MA1Max":50},"MA1",5)==35)
	var conditions := {"worn":{0:{13:2},3:{13:1}},"unlock":false,"faction":4,"factions":{"4":{"Elemental":2}}}
	var output := []
	assert(details.activation(items["1"],4,conditions,true,3,output)==2)
	assert(output[0][0].contains("(2/3)"))
	assert(details.activation(items["1"],4,conditions,false,3,[])==0)
	conditions.unlock = true
	assert(details.activation(items["1"],4,conditions,true,3,[])==3)
	var bar = stars.new()
	root.add_child(bar)
	bar.configure(25,"yellow",Color.WHITE,{})
	assert(bar.full==12 and bar.half and bar.frame(true)=="3499-2")
	bar._process(0.31)
	assert(bar.frame(false)=="3500-2")
	bar.configure(2,"green",Color.WHITE,{})
	assert(bar.frame(false)=="3481-1" and not bar.is_processing())
	bar.free()
	panel.free()
	print("PASS item panels, half stars, color, comparison, generated stats, price and actions")
