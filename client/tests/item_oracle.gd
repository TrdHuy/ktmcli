extends RefCounted

static func additions(expected:Array,bag):
	var role := {1:7}
	var packet := {1:7,2:40,3:100,4:2,5:3,6:1,7:0,8:1,9:"2026-03-01 22$24$59",10:70,11:2,12:{},13:-1,14:"part",15:5}
	for pair in [[1,8],[2,-1],[7,1]]:
		var invalid := packet.duplicate()
		invalid[pair[0]] = pair[1]
		assert(not bag.add(role,invalid))
	assert(not role.has(27))
	var added:Dictionary = bag.add(role,packet)
	assert(added.row.size()==expected.size())
	for i in expected.size():
		assert(added.row[i+1]==expected[i])
	assert(not bag.add(role,packet) and role[27].size()==1)
	print("PASS bag notification fields and duplicate suppression")

static func catalogs(source:Dictionary,items:Dictionary,automation,food,camp,stones):
	assert(source.mounts>0)
	print("PASS original and current unrolled mount labels ",source.mounts)
	var bag := []
	var meals := []
	var drinks := []
	var state := {"auto_config":{1:{14:false},3:{8:true}},"effects":[],"zones":{1:{4:20022}}}
	var clock := 0
	for key in items:
		var id := int(key)
		var row := {1:id,2:id,9:1}
		bag.append(row)
		# Food only, without the potion choices.
		var offer := {"auto_config":{1:{4:true,1:false,12:-1,13:-1,2:0,3:0}},"goods":[row],"effects":[]}
		clock += camp.Intervals.WINE
		if food.tick(clock,offer,items,true).get("uses"):
			meals.append(id)
		state.goods = [row]
		# Each check comes after the wine interval, so every item is offered.
		if camp.support(clock,state,items).has("wine"):
			drinks.append(id)
	var picks:Dictionary = automation.choices([],{},{},{},0,0,items,bag,{})
	for key in ["hp","mp"]:
		assert(picks[key].map(func(x):return x.id)==source[key].map(func(x):return int(x)))
	assert(meals==source.food.map(func(x):return int(x)) and drinks==source.wine.map(func(x):return int(x)))
	stones.load_items(items)
	var crystals:Array = source.crystals.map(func(x):return int(x))
	assert(stones.stones.size()==crystals.size() and crystals.all(func(id):return stones.stones.has(id)))
	print("PASS HP, MP, food, wine and crystal directories ",[picks.hp.size(),picks.mp.size(),meals.size(),drinks.size(),crystals.size()])

static func labels(lines:Array) -> Array:
	var out := []
	for line in lines:
		for label in line[0].split("\n",false):
			if label.strip_edges():
				out.append(label.strip_edges())
	return out

static func expected(text:String) -> Array:
	var tags := RegEx.create_from_string("<[^>]+>")
	return labels([[tags.sub(text.replace("<enter>","\n").replace("<br>","\n"),"",true)]])

static func skills(cases:Array,details):
	var spells := {"skills":{"7":{"Name":"A","FullDesc":"Test","RawPropertiesConfig":"a"},
		"8":{"Name":"B","FullDesc":"Other","RawPropertiesConfig":"b"}},
		"curves":{"a":{"9":{"1":[1,1,[1,2,3,4,5,6,7,8,9,10]]}},"b":{"9":{"1":[1,1,[10,20,30,40,50,60,70,80,90,100]]}}}}
	var context := {"spells":spells,"generated":{22:{3:true,4:[1,-1,3,0]}}}
	var symbols := {"ids":{"9":{"Description":"Aura: {0}","SymbolName":"aura"}},"rules":{"9":["9",["+0"]]}}
	assert(cases.size()==20)
	for sample in cases:
		var item := {}
		var lines := []
		if sample.has("tier"):
			item = {"DetailType":14,"Level":sample.tier,"FightPower":2,
				"BookProperty":{"StrInitMin":640,"StrInitMax":930,"DexInitMin":210,"DexInitMax":810,
				"VitInitMin":310,"VitInitMax":910,"EngInitMin":410,"EngInitMax":920,
				"SkillID1":7 if sample.learned else 0,"SkillID4":8 if sample.learned else 0}}
			var row := {1:22,8:"rolled" if sample.level else ""}
			details.book_attributes(item,row,{0:str(int(sample.level)),1:"18",2:"241"},context,lines)
		else:
			item = {"DetailType":15,"NearbyZhenSkill":int(sample.nearby),"ZhenSkillID":int(sample.world)}
		details.special_skills(item,symbols,context,lines)
		assert(labels(lines)==expected(sample.body),str([labels(lines),expected(sample.body)]))
	print("PASS book previews, generated bonuses, skill levels and formation labels ",cases.size())

static func panels(cases:Array,details,panel,items:Dictionary,symbols:Dictionary):
	assert(cases.size()==84)
	for sample in cases:
		var row := {1:44,2:int(sample.ItemID),3:int(sample.loc),4:0,10:int(sample.equipped),12:100,
			13:int(items[str(int(sample.ItemID))].get("Series",0))}
		var slots := {}
		var slot := int(sample.slot)
		var old := int(sample.old)
		if sample.equipped:
			slots[slot] = row if sample.loc==slot else {1:43,2:old,3:slot,4:0,10:0,12:100,13:int(items[str(old)].Series)}
		var offer := int(sample.offer)
		var listing := {10:17 if offer==4 else 0,11:int(sample.token) if offer==5 else 0,12:20001}
		var shop := {"currency":offer,"listing":listing} if offer>=0 else {}
		var buttons := [{"label":"preview","intent":{"op":"inspect"}}] if sample.equipped else []
		var data:Dictionary = details.details(row,slots,items,symbols,{},shop,buttons)
		assert(data.main.name==sample.Title and data.main.icon==sample.IconBundleDir+"/"+sample.IconSpriteName)
		assert(data.main.price==sample.PriceText and data.main.author==sample.AuthorName,str(sample))
		assert(labels(data.main.lines)==expected(sample.Content),str([labels(data.main.lines),expected(sample.Content)]))
		panel.display(data,{},{})
		assert(panel.visible and panel.cards[1].box.visible==sample.ShowSubToolTip)
		assert(panel.actions.visible==sample.ShowFunctionButtons)
		panel.close.pressed.emit()
		assert(not panel.visible and not panel.cards[0].title.text and panel.actions.get_child_count()==0)
	print("PASS tooltip content, prices, comparison, actions and close ",cases.size())
