extends RefCounted

var data := {}
var items := {}
var skills := {}
var goods := []
var energy := [0,0]
var gene := 1
var category := -1
var kind := -1
var level := -1
var recipe := {}
var ready := false
var selected := false
var sufficient := false
var displayed_skill := -1
var pending := false
var automatic := false
var duration := -1.0
var elapsed := 0.0
var percent := 0

var mode := str(ProjectSettings.get_setting("ktmcore/crafting","script"))
var core:RefCounted
var mismatches := 0

# One crafting panel owns one model. Tables are assigned by the host on open.
func bridge() -> RefCounted:
	if not core and mode in ["native","compare"] and not data.is_empty():
		if ClassDB.class_exists(&"KtmCrafting"):
			core = ClassDB.instantiate(&"KtmCrafting") as RefCounted
			core.configure(data,items)
		else:
			push_error("KTM_CRAFT missing extension")
	return core

func compare(operation:String,actual,expected):
	if actual!=expected:
		mismatches += 1
		push_error("KTM_CRAFT mismatch "+operation)

func sync_selection():
	var state:Dictionary = core.selection()
	for key in state:
		if mode=="native":
			set(key,state[key])
		else:
			compare(key,state[key],get(key))

func reset(tab:int):
	if bridge():
		core.reset(tab)
	if not core or mode=="compare":
		gene = tab
		script_choose(-1)
	if core:
		sync_selection()

func choose(group:int,type:int=-1,rank:int=-1):
	if bridge():
		core.choose(group,type,rank)
	if not core or mode=="compare":
		script_choose(group,type,rank)
	if core:
		sync_selection()

func script_choose(group:int,type:int=-1,rank:int=-1):
	category = group
	kind = type
	level = rank
	# The open recipe remains the progress source until the next item click.
	selected = false
	ready = false
	if category>=0:
		displayed_skill = category

func rank() -> int:
	if not bridge():
		return script_rank()
	var result:int = core.rank(skills)
	if mode=="native":
		return result
	var expected := script_rank()
	compare("rank",result,expected)
	return expected

func script_rank() -> int:
	return skills.get(category,{}).get(2,-1)

func preview(id:int,count:int=1) -> Dictionary:
	if not bridge():
		return script_preview(id,count)
	var result:Dictionary = core.preview(id,count,items)
	if mode=="native":
		return result
	var expected := script_preview(id,count)
	compare("preview",result,expected)
	return expected

func script_preview(id:int,count:int=1) -> Dictionary:
	const Info = preload("res://game/item_details.gd")
	var item:Dictionary = items.get(str(id),{})
	if not item:
		return {}
	var series := int(item.get("Series",0))
	var detail := int(item.get("DetailType",0))
	var source := {1:-1,2:id,3:-1,4:0,7:0,9:count,10:0,11:-1,12:100,13:series}
	var card := {"source":source,"id":id,"count":count,"icon":[],"name":item.Name,"color":Color.WHITE,
		"element":"","hue":Color.WHITE,"unbound":not item.get("IsEquip",false)}
	if series>=1 and series<=5:
		var element := Info.recommended(detail,series)
		card.element = "Hệ "+Info.ELEMENTS[element]
		card.hue = Color(Info.HUES[element])
	return card

func components() -> Dictionary:
	if not bridge():
		return script_components()
	var result:Dictionary = core.components()
	if mode=="native":
		return result
	var expected := script_components()
	compare("components",result,expected)
	return expected

func script_components() -> Dictionary:
	var products := []
	var materials := []
	if selected:
		for row in recipe.ListProduceOut:
			var card := script_preview(int(row.ItemTemplateID))
			if card:
				card.rate = int(row.Rate)
				products.append(card)
		for row in recipe.ListStuffRequest:
			var card := script_preview(int(row.ItemTemplateID),int(row.Number))
			if card:
				materials.append(card)
	return {"products":products,"materials":materials}

func choices() -> Dictionary:
	if not bridge():
		return script_choices()
	var result:Dictionary = core.choices(skills)
	if mode=="native":
		return result
	var expected := script_choices()
	compare("choices",result,expected)
	return expected

func script_choices() -> Dictionary:
	var categories := {}
	var kinds := {}
	var levels := {}
	var recipes := {}
	var cards := []
	for row in data.TotalSkill:
		if row.Gene==gene:
			categories[int(row.Belong)] = row.Name
	var found := {}
	for row in data.TotalRecipe:
		if row.Belong!=category:
			continue
		found[int(row.Kind)] = true
		if row.Kind!=kind or row.SkillLevel>script_rank():
			continue
		levels[int(row.SkillLevel)] = "Cấp độ %d"%row.SkillLevel
		if row.SkillLevel==level and row.ListProduceOut:
			var card := script_preview(int(row.ListProduceOut[0].ItemTemplateID))
			if card:
				card.recipe = int(row.ID)
				cards.append(card)
				recipes[card.recipe] = card.name
	for row in data.TotalRecipeDesc:
		if found.has(int(row.KindId)):
			kinds[int(row.KindId)] = row.Name
	return {"gene":gene,"categories":categories,"kinds":kinds,"levels":levels,"recipes":recipes,"cards":cards,
		"can_choose_kind":not found.is_empty(),"can_choose_level":kind>=0 and not kinds.is_empty()}

func select(id:int):
	if bridge():
		core.select(id,skills,energy)
	if not core or mode=="compare":
		script_select(id)
	if core:
		sync_selection()

func script_select(id:int):
	ready = false
	var index:int = data.TotalRecipe.find_custom(func(row):return row.ID==id)
	if index<0:
		return
	var next:Dictionary = data.TotalRecipe[index]
	if next.Belong!=category or next.Kind!=kind or next.SkillLevel!=level or next.SkillLevel>script_rank():
		return
	if not next.ListProduceOut or not items.has(str(int(next.ListProduceOut[0].ItemTemplateID))):
		return
	recipe = next
	selected = true
	sufficient = energy[gene]>=recipe.Cost
	# Browsing another recipe while crafting cannot replace the outstanding
	# request. The server only replies to the first one.
	ready = sufficient and not pending

func quantity(id:int) -> int:
	if not bridge():
		return script_quantity(id)
	var result:int = core.quantity(id,goods)
	if mode=="native":
		return result
	var expected := script_quantity(id)
	compare("quantity",result,expected)
	return expected

func script_quantity(id:int) -> int:
	var count := 0
	for row in goods:
		if row[2]==id:
			count += row[9]
	return count

func request() -> Dictionary:
	if not bridge():
		return script_request()
	var result:Dictionary = core.request(automatic,goods)
	if mode=="native":
		automatic = result.automatic
		sync_selection()
		return result.order
	var expected := script_request()
	compare("request",result.order,expected)
	compare("automatic",result.automatic,automatic)
	sync_selection()
	return expected

func script_request() -> Dictionary:
	if pending:
		return {}
	if not recipe:
		automatic = false
		return {"warning":"Hãy chọn một sản phẩm chế!"}
	if not ready:
		return {}
	for material in recipe.ListStuffRequest:
		var id := int(material.ItemTemplateID)
		if items.has(str(id)) and script_quantity(id)<material.Number:
			automatic = false
			return {"warning":"Số lượng %s không đủ!"%items[str(id)].Name}
	pending = true
	ready = false
	return {"op":"craft","id":int(recipe.ID)}

func begin():
	if recipe:
		percent = 0
		elapsed = 0.0
		if bridge():
			duration = core.begin()
			if mode=="compare":
				compare("begin",duration,recipe.MakeTime/18.0)
		if not core or mode=="compare":
			duration = recipe.MakeTime/18.0

func advance(delta:float):
	if duration>=0:
		var progress:Array = []
		if core:
			progress = core.advance(delta)
			if mode=="native":
				elapsed = progress[0]
				duration = progress[1]
				percent = progress[2]
				return
		elapsed += delta
		percent = mini(100,int(100.0*elapsed/duration)) if duration>0 else 100
		if percent==100:
			duration = -1.0
		if core:
			compare("progress",progress,[elapsed,duration,percent])

func finish():
	if bridge():
		core.finish()
	if not core or mode=="compare":
		script_finish()
	if core:
		sync_selection()

func script_finish():
	pending = false
	ready = true

func details() -> String:
	if not bridge():
		return script_details()
	var result:String = core.details(goods)
	if mode=="native":
		return result
	var expected := script_details()
	compare("details",result,expected)
	return expected

func script_details() -> String:
	if not selected:
		return ""
	var lines := PackedStringArray(["Tiêu hao %d · Kinh nghiệm +%d"%[recipe.Cost,recipe.ExpGain]])
	for row in recipe.ListProduceOut:
		var item:Dictionary = items.get(str(int(row.ItemTemplateID)),{})
		if item:
			lines.append("%s · %d%%"%[item.Name,row.Rate])
	for row in recipe.ListStuffRequest:
		var id := int(row.ItemTemplateID)
		if items.has(str(id)):
			lines.append("%s · %d/%d"%[items[str(id)].Name,script_quantity(id),row.Number])
	return "\n".join(lines)

func observe(session:Dictionary):
	energy = session.energy
	goods = session.goods if session.goods is Array else []
	skills = session.trades if session.trades is Dictionary else {}
	for event in session.production:
		if event==50058:
			begin()
		elif event==50059:
			finish()

func status() -> Dictionary:
	if not bridge():
		return script_status()
	var result:Dictionary = core.status(skills,energy,automatic)
	if mode=="native":
		return result
	var expected := script_status()
	compare("status",result,expected)
	return expected

func script_status() -> Dictionary:
	var points := "Tinh lực %d"%energy[1] if gene==1 else "Hoạt lực %d"%energy[0]
	var skill:Dictionary = skills.get(displayed_skill,{})
	var skill_level:int = skill.get(2,-1)
	var current:int = skill.get(3,-1)
	var threshold := 0
	if skill_level>=0:
		var index:int = data.TotalExp.find_custom(func(row):return row.Level==skill_level+1)
		threshold = int(data.TotalExp[index].Exp) if index>=0 else 0
	points += " · Cấp "+(str(skill_level) if skill_level>=0 else "N/A")
	var label := "%d/%d"%[current,threshold] if threshold>0 else "Cấp tối đa"
	if current==-1:
		label = "N/A"
	return {"percent":percent,"summary":points,"experience":current,"threshold":threshold,
		"cost":int(recipe.Cost) if selected else 0,"gain":int(recipe.ExpGain) if selected else 0,
		"selected":selected,"sufficient":sufficient,"text":points+" · Kinh nghiệm "+label,
		"pending":pending,"ready":ready,"automatic":automatic}
