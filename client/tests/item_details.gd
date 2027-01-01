extends RefCounted

# The rating and tooltip tables of these checks, with optional modifier rows
# and signet levels loaded through setup like the game data.
static func tables(modifiers:=[],levels:={}) -> Dictionary:
	return {"sets":[{"SuiteID":1.0,"Name":"Set","Foot":"Boot","Cuff":"Cuff","Pendant":"Charm","ListActive":[
		{"SuiteName":"hit","SuiteMAPA1":5,"SuiteMAPA2":0,"SuiteMAPA3":0},
		{"SuiteName":"ice_resisttime","SuiteMAPA1":4,"SuiteMAPA2":0,"SuiteMAPA3":0}]}],"levels":levels,"modifiers":modifiers,"values":{"Magic_Combine_Def":{"MagicSourceDef":[],"MagicDescDef":[]},
		"List_Equip_Random_Pos":[],"List_Equip_Type_Rate":[{"EquipType":6,"Value":100}],"List_Equip_Level":[{"Level":1,"Value":100}],
		"List_StarLevelStruct":[{"StarLevel":7.0,"NameColor":"purple"}],"List_Enhance_Value":[],
		"List_Equip_StarLevel":[{"EQUIP_DETAIL_TYPE":6,"EQUIP_LEVEL_1":20000,"STAR_LEVEL":7.0}]}}

static func run(root,model,view,stars):
	var details = model.new()
	assert(details.wealth_text(74982401)=="7498.2400")
	assert(details.wealth_text(112518028)=="11251.8030")
	assert(details.wealth_text(163840625)=="16384.0620")
	assert(details.wealth_text(163841875)=="16384.1880")
	details.setup(tables())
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
	assert(result.main.lines[-1][0]=="Hit: +9" and result.other.lines[-2][0]=="Hit: +7" and result.other.lines[-1][0]=="")
	assert(result.main.price=="Giá bán: 49 Bạc khóa" and result.main.author=="Creator")
	assert(result.other.name=="Charm - Chưa cường hóa" and result.other.price=="Giá bán: 49 Bạc")
	assert(details.details(worn[6],worn,items,symbols).other.is_empty())
	var previous:Dictionary = worn[6].duplicate()
	previous[1] = 23
	previous[4] = 2
	var rows := [row,previous,worn[6]]
	# The grid retains the latest entry, but comparison follows the first matching slot.
	var compared:Dictionary = details.details(row,worn,items,symbols,{"owned":rows})
	assert(compared.other.name=="Charm +2")
	assert(details.details(previous,worn,items,symbols,{"owned":rows}).other.is_empty())
	assert(not details.details(worn[6],worn,items,symbols,{"owned":rows}).other.is_empty())
	assert(worn[6][1]==22)
	var reserve := previous.duplicate()
	reserve[3] = 106
	assert(not details.details(reserve,worn,items,symbols,{"owned":rows}).other.is_empty())
	rows.push_front({1:99,2:9999,3:6})
	assert(details.details(row,worn,items,symbols,{"owned":rows}).other.is_empty())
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
	check_shop(panel,details,items,symbols)
	check_gear(panel,details,items,symbols)
	check_signet(panel,details,items,symbols)
	check_forge(details)
	check_hidden(panel,details,items,symbols)
	check_wrapped_labels(panel,result)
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
	bar.configure(25,"yellow",Color.WHITE,{},true)
	assert(bar.full==12 and bar.half and bar.frame(true)=="3499-2")
	bar._process(0.31)
	assert(bar.frame(false)=="3500-2")
	bar.configure(2,"green",Color.WHITE,{})
	assert(bar.frame(false)=="3481-1" and not bar.is_processing())
	check_stars(bar,panel,result)
	bar.free()
	panel.free()
	special(details,items["1"])
	print("PASS item panels, half stars, color, comparison, generated stats, price and actions")

static func special(details,template:Dictionary):
	var item := template.duplicate(true)
	var items := {"1":item}
	var row := {1:22,2:1}
	var symbols := {"names":{"hit":{"Description":"Hit: {0}"},"ice_resisttime":{"Description":"Ice: {0}"}},
		"ids":{"9":{"Description":"Aura: {0}","SymbolName":"aura"}},"rules":{"9":["9",["+0"]]}}
	item.SuiteID = 1
	var worn := {4:{2:1},5:{2:1}}
	var lines:Array = details.details(row,worn,items,symbols).main.lines
	assert(lines.has(["Set(2/3)","6060ff"]) and lines.has(["Boot","fff200"]) and lines.has(["Charm","c2c2c2"]))
	assert(lines.has(["(2 cái)Hit: +5","2df600"]) and lines.has(["(3 cái)Ice: -4","c2c2c2"]))
	var owned := [{2:1,3:-1},{2:1,3:4},{2:1,3:5},{2:1,3:99},{2:1,3:100}]
	lines = details.details(row,worn,items,symbols,{"owned":owned}).main.lines
	assert(lines.has(["Set(3/3)","6060ff"]) and lines.has(["Charm","c2c2c2"]))
	owned.append({2:1,3:9})
	lines = details.details(row,worn,items,symbols,{"owned":owned}).main.lines
	assert(lines.has(["Set(4/3)","6060ff"]) and lines.has(["Charm","fff200"]))
	worn[9] = {2:1}
	assert(details.details(row,worn,items,symbols).main.lines.has(["(3 cái)Ice: -4","2df600"]))
	item.DetailType = 12
	item.RiderProp = [{"RidePropType":"hit","RidePropPA1Min":21,"RidePropPA2Min":-1,"RidePropPA3Min":0}]
	lines = details.details(row,{},items,symbols).main.lines
	assert(lines[-2][0]=="Hit: 21" and lines[-1][0]=="" and not lines.has(["Hit: +7","05ffe6"]))
	symbols.names.hit.Description = "Hit: <color=yellow>{0}</color>"
	item.RiderProp.append({"RidePropType":"unknown","RidePropPA1Min":0,"RidePropPA2Min":0,"RidePropPA3Min":0})
	lines = details.details(row,{},items,symbols).main.lines
	assert(lines[-3]==details.colored_row("Hit: <color=yellow>21</color>","05ffe6"))
	assert(lines[-2]==["Symbol Not Found :unknown","ffffff"])
	symbols.names.hit.Description = "Hit: {0}"
	var spells := {"skills":{"7":{"Name":"A","FullDesc":"<b>Test</b>","RawPropertiesConfig":"a"},
		"8":{"Name":"B","FullDesc":"","RawPropertiesConfig":"b"}},
		"curves":{"a":{"9":{"1":[1,1,[1,2,3,4,5,6,7,8,9,10]]}},"b":{"9":{"1":[1,1,[10,20,30,40,50]]}}}}
	var context := {"spells":spells,"generated":{22:{1:1,2:[1,-1,-1],3:true,4:[1,-1,-1,-1]}}}
	row[8] = "rolled"
	assert(details.details(row,{},items,symbols,context).main.lines.has(["Hit: +8","05ffe6"]))
	item.DetailType = 14
	item.Level = 2
	item.BookProperty = {"StrInitMin":640,"StrInitMax":930,"SkillID1":7}
	item.FightPower = 2
	row[14] = {0:"3",1:"18",2:"241"}
	lines = details.details(row,{},items,symbols,context).main.lines
	assert(lines.has(details.colored_row("<color=#93f500>Sức:</color> <color=#ffda05>+13</color>")))
	assert(lines.has(details.colored_row("Luyện: <color=#ffda05>18/241</color>")))
	assert(lines.has(details.colored_row("<color=#057aff>Kỹ năng 1: <color=#f5e400>A</color></color>")))
	assert(lines.has(["Test","b8f2ff"]) and lines.has(["Aura: +1","ffffff"]) and lines.has(["Aura: +10","ffffff"]))
	row.erase(8)
	lines = details.details(row,{},items,symbols).main.lines
	assert(lines.has(details.colored_row("<color=#93f500>Sức:</color> <color=#ffda05>+6 đến 9</color>")))
	assert(lines.has(details.colored_row("Luyện: <color=#ffda05>0/240</color>")))
	item.DetailType = 15
	item.NearbyZhenSkill = 8
	item.ZhenSkillID = 7
	lines = details.details(row,{},items,symbols,context).main.lines
	assert(lines[-5]==details.colored_row("<color=#52f1ff>Cấp 5</color> [<color=red>Cấp cao nhất</color>]"))
	assert(lines[-4][0]=="Hiệu quả toàn bản đồ" and lines[-3][0]=="Aura: +50")
	assert(lines[-2][0]=="Hiệu quả lân cận" and lines[-1][0]=="Aura: +5")
	print("PASS sets, mounts, books and formations")

static func check_stars(bar,panel,result):
	for pair in [["blue",3480,3482],["purple",3496,3498],["orange",3492,3494],["yellow",3499,3500]]:
		bar.configure(3,pair[0],Color.WHITE,{})
		for i in range(1,11):
			assert(bar.frame(true)=="%d-%d"%[pair[1],i])
			assert(bar.frame(false)=="%d-%d"%[pair[2],i])
			bar._process(0.2)
		assert(bar.frame(false)=="%d-1"%pair[2])
	bar.configure(1,"yellow",Color.WHITE,{},true)
	for n in [2,3,4,2]:
		assert(bar.frame(true)=="3499-%d"%n)
		bar._process(2.0/3)
	bar.configure(2,"yellow",Color.WHITE,{},true)
	for n in [1,2,3,4,5,6,7,1]:
		assert(bar.frame(false)=="3500-%d"%n)
		bar._process(2.0/7)
	bar.configure(0,"blue",Color.WHITE,{})
	assert(not bar.visible and not bar.is_processing())
	var comparison:Dictionary = result.duplicate(true)
	for row in [comparison.main,comparison.other]:
		row.units = 25
		row.quality = "yellow"
	panel.display(comparison,{},{})
	for card in panel.cards:
		var icon = card.stars
		assert(icon.full==12 and icon.half)
		icon._process(0.3)
		assert(icon.frame(false)=="3500-2" and icon.frame(true)=="3499-2")
		icon._process(0.3)
		icon._process(0.07)
		assert(icon.frame(false)=="3500-3" and icon.frame(true)=="3499-3")
		icon._process(1.2)
		assert(icon.frame(false)=="3500-4" and icon.frame(true)=="3499-4")
	panel.hide()
	panel.cards[0].stars._process(0.75)
	assert(panel.cards[0].stars.frame(true)=="3499-4")
	print("PASS equipment star sequences, tooltip overrides and independent clocks")

static func check_shop(panel,details,items:Dictionary,symbols:Dictionary):
	var offer := {"currency":2,"listing":{5:302,6:2,8:2,12:70}}
	var role := {"standing":null,"reputation":[{"Id":3,"Class":[{"Id":2,"Name":"A","Level":[{"Id":2,"Name":"B"}]}]}],
		"mantles":[{"RoleValue":10},{"RoleValue":50},{"RoleValue":30}],"wealth":900000}
	var footer:Label = panel.cards[0].author
	var mixed := "<coloe=blue>First<color><enter><color=Red>Second<color>"
	assert(details.colored_row(mixed)[2]=="First</color>\n<color=Red>Second</color>")
	for score in [-1,1,2,3]:
		role.standing = [{1:301,2:9},{1:302,2:score}] if score>=0 else null
		var data:Dictionary = details.details({2:2},{},items,symbols,role,offer)
		panel.display(data,{},{})
		assert(footer.text=="Danh vọng A (Cấp 2) - B")
		assert(footer.get_theme_color("font_color")== panel.cards[0].Look.tone(Color.RED if score<2 else Color("00ff0f")))
		assert(panel.cards[0].body.get_parsed_text().contains("Item\nLine"))
		assert(data.main.lines[-1][2]=="<color=yellow>Item</color>\nLine")
	# An unknown reputation category falls through to the mantle level.
	offer.listing[5] = 304
	for wealth in [0,299999,300000,500000]:
		role.wealth = wealth
		panel.display(details.details({2:2},{},items,symbols,role,offer),{},{})
		assert(footer.text=="Vinh dự tài phú cấp 2")
		assert((footer.get_theme_color("font_color")==panel.cards[0].Look.tone(Color.RED))==(wealth<300000))
	role.wealth = 0
	panel.display(details.details({2:2,14:{3:"Maker"}},{},items,symbols,role,offer),{},{})
	assert(footer.text=="Maker" and footer.get_theme_color("font_color")==panel.cards[0].Look.tone(Color("00ff0f")))
	print("PASS item intro, maker and shop reputation before indexed mantle requirement")

static func check_gear(panel,details,items:Dictionary,symbols:Dictionary):
	var item:Dictionary = items["1"].duplicate(true)
	item.DetailType = 17
	item.Level = 7
	item.MakeCost = 153000
	item.ListReqProp.append_array([{"ReqPropType":6,"ReqPropValue":3},{"ReqPropType":1,"ReqPropValue":2},
		{"ReqPropType":8,"ReqPropValue":1},{"ReqPropType":7,"ReqPropValue":2}])
	var role := {"now":63871286400000,"level":8,"sex":0,"route":2,"faction":3,
		"factions":{"3":{"ID":3,"Elemental":2,"Name":"A","Subs":{"2":{"ID":2,"Name":"B"}}}}}
	var row := {2:1,4:0,6:"2025-01-03 00:00:00",10:1,12:30,13:2}
	var tier := "Phân giải thu được %d Ngũ Hành Hồn Thạch"
	for state in [["2025-01-03 00:00:00",10],["2025-01-01 23:59:59",-1],["",153]]:
		row[6] = state[0]
		var card:Dictionary = details.details(row,{},{"1":item},symbols,role)
		panel.display(card,{},{})
		var text:String = panel.cards[0].body.get_parsed_text()
		if state[1]<0:
			assert(not text.contains("Phân giải thu được"))
		else:
			assert(text.contains(tier%state[1]))
		var lines:Array = card.main.lines
		assert(lines.any(func(l):return l.size()>2 and l[2]=="Yêu cầu cấp độ: <color=#5d8bda>9</color>"))
		assert(lines.any(func(l):return l.size()>2 and l[2]=="Yêu cầu ngũ hành: <color=#00ff00>Mộc</color>"))
		assert(lines.any(func(l):return l.size()>2 and l[2]=="Độ bền: <color=#ff3029>30/100</color>"))
	# Signed overflow changes the projected count, not eligibility.
	item.MakeCost = 112500000
	for days in [19,20]:
		row[6] = "2025-01-%02d 00:00:00"%(days+1)
		panel.display(details.details(row,{},{"1":item},symbols,role),{},{})
		var text:String = panel.cards[0].body.get_parsed_text()
		assert(text.contains("Có thể phân giải"))
		assert(text.contains(tier%(71250 if days==19 else -68165)))
	row[4] = 1
	panel.display(details.details(row,{},{"1":item},symbols,role),{},{})
	assert(not panel.cards[0].body.get_parsed_text().contains("Phân giải thu được"))
	print("PASS refinement quantity, timed mantles, forge exclusion and equipment conditions")

static func check_hidden(panel,details,items:Dictionary,symbols:Dictionary):
	var gear:Dictionary = items["1"].duplicate(true)
	gear.HiddenProp = [{"Index":1,"MagicLevel":3,"MagicName":"hit"},{"Index":2,"MagicLevel":3,"MagicName":"hit"}]
	var roll := {"MA1Min":10,"MA1Max":20,"MA2Min":0,"MA2Max":0,"MA3Min":0,"MA3Max":0,"ItemValue":0,"Suffix":""}
	details.setup(tables([roll.merged({"MagicName":"hit","Level":3})]))
	var preview := {"GreenProp":gear.HiddenProp}
	var base := []
	details.attributes(preview,{1:13,4:0},symbols,0,{},base)
	assert(base.size()==4 and base[0][0]=="" and base[1][0]=="Hit: +10 đến 20" and base[3][0]=="")
	base.clear()
	details.attributes(preview,{1:13,4:0,8:"rolled"},symbols,0,{"generated":{13:{5:1,6:[5,-1,-1]}}},base)
	assert(base.size()==3 and base[0][0]=="" and base[1][0]=="Hit: +15 (10 - 20)" and base[2][0]=="")
	var inventory := {"1":gear,"7":{"ListEnhance":[{"EnhMAName":"active_all_ornament"}]}}
	var reserve := {2:7,3:-1}
	var row := {1:13,2:1,3:-1,8:"set",13:4}
	var ctx := {"owned":[row,reserve],"generated":{13:{7:2,8:[5,-1,-1,8,-1,-1]}}}
	for slot in [-1,106]:
		reserve[3] = slot
		var card:Dictionary = details.details(row,{},inventory,symbols,ctx)
		panel.display(card,{},{})
		var lines:Array = card.main.lines
		var text:String = panel.cards[0].body.get_parsed_text()
		# The reserve set can enable every hidden modifier but is never a suite piece.
		var active:bool = slot>=0
		assert(text.contains("Kích hoạt ngũ hành: (%d/2)"%int(active)))
		assert(text.contains("Mũ (Mộc) - Vũ Khí (Mộc) - Nhân vật (Mộc)"))
		assert(lines[-1][1]==("2df600" if active else "c2c2c2"))
		assert(lines[-1][2].ends_with("<color=#ff4de4>(10 - 20)</color>"))
		assert(lines[-3][2].contains("<color=#ffff05>Nhân vật (Mộc)")==active)
	reserve[3] = -1
	var unknown := {2:9999,3:0,13:2}
	var matching := {2:1,3:0,13:2}
	var different := {2:1,3:0,13:1}
	ctx.owned = [row,unknown,matching,different]
	assert(str(details.details(row,{0:different},inventory,symbols,ctx).main.lines).contains("Kích hoạt ngũ hành: (1/2)"))
	ctx.owned = [row,unknown,different,matching]
	assert(str(details.details(row,{0:matching},inventory,symbols,ctx).main.lines).contains("Kích hoạt ngũ hành: (0/2)"))
	ctx.generated[13][7] = 0
	assert(not str(details.details(row,{},inventory,symbols,ctx).main.lines).contains("Kích hoạt ngũ hành"))
	details.setup(tables())
	print("PASS hidden modifiers, paired elements, reserve unlock and empty rolls")

static func check_wrapped_labels(panel,result:Dictionary):
	var data := result.duplicate(true)
	panel.display(data,{},{})
	var base = panel.cards[0]
	var original := [base.title.size,base.stars.position,base.body.position,base.footer.size]
	data.main.title = "Thủy Hoàng Chiến Thần Băng Tinh Hương Nang - Chí mạng - Chưa cường hóa"
	data.main.author = "Danh vọng Liên đấu liên server (Cấp 3) - Thân mật"
	data.main.price = "Giá mua: 9 Vạn 1234 Huyền Tinh hoàn mỹ"
	data.other.title = data.main.title
	panel.display(data,{},{})
	for card in panel.cards:
		for label in [card.title,card.author,card.price]:
			assert(label.get_line_count()==label.get_visible_line_count())
		assert(card.title.position.y+card.title.size.y<=card.stars.position.y)
		assert(card.stars.position.y+card.stars.size.y*card.stars.scale.y<=card.body.position.y)
		assert(card.footer.size.y>=card.author.size.y and card.footer.size.y>=card.price.size.y)
	panel.display(result,{},{})
	assert(original==[base.title.size,base.stars.position,base.body.position,base.footer.size])
	print("PASS long equipment titles, comparison, shop requirement, price and layout reset")

static func check_signet(panel,details,items:Dictionary,symbols:Dictionary):
	var seal:Dictionary = items["1"].duplicate()
	seal.DetailType = 16
	items["73"] = seal
	details.setup(tables([],{"0":{"Value":100,"UpgardeExp":10},"1":{"Value":200,"UpgardeExp":34},"2":{"Value":300,"UpgardeExp":55}}))
	var row := {1:91,2:73,4:0,10:1,14:{0:"1|4",1:"2|7"}}
	var strong := ["","Mộc","Thổ","Hỏa","Kim","Thủy"]
	var weak := ["","Hỏa","Kim","Thổ","Thủy","Mộc"]
	for element in 6:
		row[13] = element
		panel.display(details.details(row,{},items,symbols),{},{})
		var text:String = panel.cards[0].body.get_parsed_text()
		assert(text.contains("Cường hóa ngũ hành tương khắc: +1 (Luyện thành: 4/34)"))
		assert(text.contains("Nhược hóa ngũ hành tương khắc: +2 (Luyện thành: 7/55)"))
		if element:
			assert(text.contains("Tăng cường hiệu quả khắc chế đối với Môn phái hệ "+strong[element]))
			assert(text.contains("Giảm thiểu hiệu quả khắc chế của Môn phái hệ "+weak[element]))
		else:
			assert(not text.contains("hiệu quả khắc chế"))
	row[14] = {0:"2|bad",1:"1|4"}
	panel.display(details.details(row,{},items,symbols),{},{})
	var malformed:String = panel.cards[0].body.get_parsed_text()
	assert(malformed.contains("tương khắc: +2 (Luyện thành: 0/0)"))
	assert(malformed.contains("tương khắc: +0 (Luyện thành: 0/0)"))
	row.erase(14)
	panel.display(details.details(row,{},items,symbols),{},{})
	assert(not panel.cards[0].body.get_parsed_text().contains("Luyện thành"))
	details.setup(tables())
	items.erase("73")
	print("PASS both signet tracks, five elements, partial and absent parameters")

static func check_forge(details):
	var item := {"DetailType":1,"ListEnhance":[]}
	for key in ["ignoreresist_p","ice_resisttime","missing"]:
		item.ListEnhance.append({"EnhMAName":key,"EnhMAPA1Min":4,"EnhMAPA2Min":0,"EnhMAPA3Min":0,"EnhTimes":4 if not item.ListEnhance else 12})
	var symbols := {"names":{"ignoreresist_p":{"Description":"{0} <color=yellow>{1}%</color>"},"ice_resisttime":{"Description":"Ice: <color=red>{0}</color>"}}}
	var lines := []
	details.enhancement(item,4,1,symbols,lines)
	assert(lines[1]==["Cường hóa: (4/12)","057aff"])
	assert(lines[2]==details.colored_row("(+4)   <color=#ffe552>Kim</color> <color=yellow>+4%</color>","2df600"))
	assert(lines[3]==["(+12) Ice: -4","c2c2c2"])
	assert(lines[4]==["Symbol Not Found :missing","ffffff"])
	item.ListEnhance.resize(1)
	lines.clear()
	details.enhancement(item,0,1,symbols,lines)
	assert(lines[2]==["(+4) Kim +4%","c2c2c2"])
	print("PASS set slots, active enhancement colors, missing symbols and unreached ranks")
