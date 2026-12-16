extends RefCounted

static func run(enhance,refine,cases:Array,items:Dictionary,upgrades:Dictionary):
	enhance.inventory.set_recipes(upgrades.recipes)
	var quoted := 0
	for data in cases:
		var source := int(data.source)
		var book := int(data.book)
		var product := int(data.product)
		var level := int(data.level)
		var slots := {}
		var stock := {1:{2:source,4:level},2:{2:book},3:{2:product,4:level}}
		for i in data.ids.size():
			slots[i] = i+4
			stock[i+4] = {2:int(data.ids[i])}
		refine.recipes = {source:{book:[product]}}
		refine.target = 1
		refine.recipe = 2
		refine.slots = slots
		refine.stock = stock
		var price:Dictionary = refine.quote(items,upgrades.values)
		assert(price.money==data.fee and price.rate==data.rate,str(data))
		if data.next==null:
			continue
		enhance.target = 3
		enhance.slots = slots
		enhance.stock = stock
		var cost:Dictionary = enhance.requirement(items,upgrades.values)
		assert(cost.money==data.next.nMoney and cost.rate==data.next.nTrueProb,str(data))
		assert(mini(cost.rate,100)==data.next.nProb)
		var displayed:Dictionary = enhance.quote(items,upgrades.values)
		assert(displayed==({"money":0,"rate":0} if slots.is_empty() else cost))
		quoted += 1
	assert(cases.size()==11*17*3 and quoted>0)
	print("PASS refinement quotes ",cases.size(),", enhancement quotes ",quoted)

static func appearance(render,gear,parts:Dictionary,items:Dictionary,row:Dictionary):
	var id := int(row.id)
	for sex in 2:
		var layers:Dictionary = render.wardrobe(parts,items,sex==0,[id,id,id,id,id],true)
		assert([layers.Armor,layers.Weapon,layers.Head,layers.Mantle,layers.Rider]==row.parts[sex],str(id))
	var stars := 0 if not row.stars else int(row.stars.StarLevel)
	assert(gear.tier(stars)==row.glow,str(id))

static func requirements(row:Dictionary,item:Dictionary,bag,details,calendar):
	assert((row.allowed[0]==null)==(row.allowed[1]==null))
	for faction in [-1,3]:
		var context := {"faction":faction,"level":1 if faction<0 else 90,"route":2,
			"sex":0 if faction<0 else 1,"factions":{"3":{"Elemental":4}}}
		var expected = row.allowed[int(faction==3)]
		if expected==null:
			# Upstream throws before returning. Preserve the existing empty-list
			# behavior here and report this group separately from exact matches.
			assert(item.IsEquip and not item.has("ListReqProp") and bag.eligible(item,context))
		else:
			assert(bag.eligible(item,context)==expected,str(row.id))
	var series:int = item.get("Series",0)
	var detail:int = item.get("DetailType",0)
	assert(details.recommended(detail,series)==row.series,str(row.id))
	var source:Dictionary = calendar.preview(int(row.id),item,{},{}).source
	assert([source[2],source[13],source[12],source[9]]==row.preview.map(func(x):return int(x)),str(row.id))

static func cards(details,goods:Dictionary,cases:Array,symbols:Dictionary,calendar):
	var context:Dictionary = details.equipment_context({},goods,{})
	assert(cases.size()==136)
	for row in cases:
		var item:Dictionary = goods[str(int(row.id))]
		var cell:Dictionary = calendar.preview(int(row.id),item,{},context)
		assert(cell.name==row.name)
		cell.source[13] = int(row.series)
		var panel:Dictionary = details.card(cell.source,item,goods,symbols,context,{})
		var text := ""
		for line in panel.lines:
			if line[0].begins_with("Dùng cho "):
				text = line[2]
		assert(text==row.recommend,str([row.id,row.series,text,row.recommend]))
		var color:Color = panel.color
		var link := '<color=#%s><link="ITEM_%d">[%s]</link></color>'%[color.to_html(false),cell.source[1],panel.name]
		assert(link==row.link,str([row.id,link,row.link]))
	print("PASS preview links and equipment element recommendations ",cases.size())

static func sets(details,goods:Dictionary,cases:Array,previews:Array,upgrades:Dictionary,symbols:Dictionary,calendar):
	details.setup(upgrades)
	cards(details,goods,previews,symbols,calendar)
	assert(cases.size()==182)
	for row in cases:
		var owned := []
		for entry in row.owned:
			owned.append({2:int(entry[0]),3:int(entry[1]),13:int(entry[2])})
		var context:Dictionary = details.equipment_context({},goods,{"owned":owned})
		assert(context.unlock==row.unlock,str(row))
		for i in row.series.size():
			assert(context.worn.get(i,{}).get(13,0)==row.series[i],str(row))
		# Compare the packaged names and both activation bonuses with the
		# complete description. The synthetic slot test below also exercises
		# slots without a caption in the real data.
		var rendered := []
		details.suite({"SuiteID":int(row.id)},goods,symbols,context,rendered)
		var caption := ""
		for line in rendered:
			var label:String = line[2] if line.size()>2 else line[0]
			caption += (details.tinted(label,line[1]) if label else "")+"\n"
		assert(caption==row.description,str([row.id,caption,row.description]))
		# Give each named slot a caption to inspect all highlighted positions.
		var template := {"SuiteID":int(row.id),"Name":"Set","ListActive":[]}
		for key in details.SET_SLOTS:
			template[key] = key
		var actual = details.suites.get(int(row.id))
		details.suites[int(row.id)] = template
		var lines := []
		details.suite(template,goods,{},context,lines)
		assert(lines[1][0]=="Set(%d/3)"%int(row.count),str(row))
		for i in row.active.size():
			assert(lines[2+i][1]==("fff200" if row.active[i] else "c2c2c2"),str(row))
		if actual:
			details.suites[int(row.id)] = actual
		else:
			details.suites.erase(int(row.id))
	print("PASS complete set descriptions, bonus colors and slot labels ",cases.size())
	print("PASS equipment set counts, slot highlights, elements and ornaments ",cases.size())

static func positions(details,gear,cases:Array):
	assert(cases.size()==27)
	for row in cases:
		var id := int(row.id)
		assert(gear.WEAPONS.get(id)==row.weapon,str(row))
		assert(details.slot_name(id)==row.position,str(row))
		assert(details.type_name(id)==row.detail,str(row))
		assert(details.compare_slot(id)==row.slot,str(row))
	print("PASS comparison positions, equipment captions and weapon names ",cases.size())

static func signets(model,levels:Dictionary,cases:Array):
	assert(cases.size()==4000)
	model.target = 1
	model.slots = {0:2}
	var missing := []
	for row in cases:
		var level := int(row.level)
		model.stock = {1:{14:{0:"%d|%d"%[level,row.xp]}},2:{9:int(row.stones)}}
		var expected := "+%d (%d/%d)"%[level,row.xp,levels[str(level)].UpgardeExp]
		if row.next==-1:
			# Keep the current value when there is no next tier to display.
			missing.append("%d:%d"%[level,row.stones])
		else:
			expected += " => +%d (%d/%d)"%[row.next,row.rest,levels[str(int(row.next))].UpgardeExp]
		assert(model.preview(levels)==expected,str(row))
	missing.sort()
	assert(missing==["1000:0","1000:1","1000:100","1000:1000","997:1000","998:1000","999:1","999:1000"])
	print("PASS signet projections ",cases.size()-missing.size(),", missing next tier ",missing.size())

static func mantles(model,goods:Dictionary,cases:Array,now:int):
	assert(cases.size()==648)
	var negative := 0
	for row in cases:
		var gear := {4:0,6:"2026-01-%02d 12:00:00"%(int(row.days)+1),10:1}
		var value = model.refined(gear,goods[str(int(row.id))],now)
		assert(row.allowed and value==row.count,str([row,value]))
		if value<0:
			negative += 1
	assert(negative==42)
	print("PASS mantle stone projections ",cases.size(),", signed negative ",negative)

static func shop(details,cases:Array,tables:Dictionary):
	var context := {"reputation":tables.reputation,"mantles":tables.mantles}
	var wealth := 0
	for row in cases:
		var listing := {5:999999,6:1,8:1}
		if row.has("amount"):
			context.wealth = int(row.amount)
			listing[8] = int(row.honor)
			wealth += 1
		else:
			listing[5] = int(row.id)
			listing[6] = int(row.rank)
			context.standing = [] if row.standing<0 else [{1:listing[5],2:int(row.standing)}]
		var result:Dictionary = details.byline({},{"listing":listing},context)
		var actual:String = result.author
		if result.get("unmet",false):
			actual = "<color=red>%s</color>"%actual
		assert(actual==row.text,str([row,actual]))
	assert(wealth>0 and cases.size()>wealth)
	print("PASS shop standing ",cases.size()-wealth,", wealth ",wealth)

static func captions(details,cases:Array,goods:Dictionary,factions:Dictionary):
	var routes := 0
	for row in cases:
		var item:Dictionary
		var context := {"factions":factions}
		if row.has("id"):
			item = goods[str(int(row.id))]
			context.sex = int(row.sex)
			context.level = 1 if context.sex==0 else 150
			context.faction = -1 if context.sex==0 else 3
			context.route = 2
		else:
			routes += 1
			context.faction = int(row.school)
			context.route = int(row.route)
			item = {"ListReqProp":[{"ReqPropType":6,"ReqPropValue":context.faction},
				{"ReqPropType":1,"ReqPropValue":context.route},{"ReqPropType":7,"ReqPropValue":int(row.element)}]}
		var lines := []
		details.requirements(item,context,lines)
		var actual := PackedStringArray()
		for line in lines.slice(1):
			actual.append(line[2] if line.size()>2 else line[0])
		var expected := PackedStringArray()
		for line in row.text.split("\n",false):
			# Met sex and level captions have a stray closing tag in the source.
			expected.append(line if line.contains("<color=") else line.trim_suffix("</color>"))
		assert(actual==expected,str([row,actual]))
	assert(routes>0 and routes<cases.size())
	print("PASS gear captions ",cases.size()-routes,", route and element combinations ",routes)

static func engravings(details,panel,upgrades:Dictionary,cases:Array,goods:Dictionary):
	details.setup(upgrades)
	panel.target = 1
	assert(cases.size()==144)
	for row in cases:
		var params := {0:row.a,1:row.b}
		var lines := []
		details.signet(params,int(row.element),lines)
		var text := ""
		for line in lines:
			text += (line[2] if line.size()>2 else line[0])+"\n"
		assert(text==row.description,str([row,text]))
		var score:Dictionary = details.calculate(goods[str(int(row.id))],0,params)
		assert(score.get("Value")==row.value,str([row,score]))
		panel.stock = {1:{14:params}}
		panel.kind = int(row.side)
		var preview:String = panel.preview(upgrades.levels)
		assert(row.readable==not preview.is_empty(),str([row,preview]))
		if row.readable:
			assert(preview.begins_with("+%d (%d/"%[row.level,row.xp]))
	print("PASS signet labels, rating and projections ",cases.size())

static func descriptions(details,upgrades:Dictionary,cases:Array,goods:Dictionary,symbols:Dictionary):
	details.setup(upgrades)
	var mounts := 0
	for row in cases:
		var item:Dictionary = goods[str(int(row.id))]
		var source := {1:2,2:int(row.id),4:int(row.forge),8:"sample" if row.rolled else ""}
		var sample:Dictionary = row.sample
		var context := {"worn":{},"unlock":false,"generated":{2:{
			1:int(sample.BasicPropCount),2:sample.BasicPropValue,5:int(sample.GreenPropCount),6:sample.GreenPropValue,
			7:int(sample.HiddenProbsCount),8:sample.HiddenProbsValue}}}
		var lines := []
		if row.mount:
			mounts += 1
			details.mount(item,source,symbols,row.element,context,lines)
		else:
			details.attributes(item,source,symbols,row.element,context,lines)
		details.enhancement(item,source[4],row.element,symbols,lines)
		var actual := PackedStringArray()
		for line in lines:
			if not line[0].is_empty():
				actual.append(line[0])
		var expected:PackedStringArray = details.markup.sub(row.attrs+row.enhance,"",true).split("\n",false)
		assert(actual==expected,str([row.id,row.rolled,actual,expected]))
	assert(mounts>0 and cases.size()>mounts)
	print("PASS attribute descriptions ",cases.size(),", mounts ",mounts)
