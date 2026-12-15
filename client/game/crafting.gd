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
var pending := false
var automatic := false
var duration := 0.0
var elapsed := 0.0
var percent := 0

func reset(tab:int):
	gene = tab
	choose(-1)

func choose(group:int,type:int=-1,rank:int=-1):
	category = group
	kind = type
	level = rank
	recipe = {}
	ready = false

func rank() -> int:
	return skills.get(category,{}).get(2,-1)

func choices() -> Dictionary:
	var categories := {}
	var kinds := {}
	var levels := {}
	var recipes := {}
	for row in data.TotalSkill:
		if row.Gene==gene:
			categories[int(row.Belong)] = row.Name
	var found := {}
	for row in data.TotalRecipe:
		if row.Belong!=category:
			continue
		found[int(row.Kind)] = true
		if row.Kind!=kind or row.SkillLevel>rank():
			continue
		levels[int(row.SkillLevel)] = str(int(row.SkillLevel))
		if row.SkillLevel==level and row.ListProduceOut:
			var item:Dictionary = items.get(str(int(row.ListProduceOut[0].ItemTemplateID)),{})
			if item:
				recipes[int(row.ID)] = item.Name
	for row in data.TotalRecipeDesc:
		if found.has(int(row.KindId)):
			kinds[int(row.KindId)] = row.Name
	return {"gene":gene,"categories":categories,"kinds":kinds,"levels":levels,"recipes":recipes}

func select(id:int):
	if not choices().recipes.has(id):
		return
	recipe = data.TotalRecipe[data.TotalRecipe.find_custom(func(row):return row.ID==id)]
	ready = energy[gene]>=recipe.Cost

func quantity(id:int) -> int:
	var count := 0
	for row in goods:
		if row[2]==id:
			count += row[9]
	return count

func request() -> Dictionary:
	if pending:
		return {}
	if not recipe:
		return {"warning":"Hãy chọn một sản phẩm chế!"}
	if not ready:
		return {}
	for material in recipe.ListStuffRequest:
		var id := int(material.ItemTemplateID)
		if items.has(str(id)) and quantity(id)<material.Number:
			automatic = false
			return {"warning":"Số lượng %s không đủ!"%items[str(id)].Name}
	pending = true
	ready = false
	return {"op":"craft","id":int(recipe.ID)}

func begin():
	if recipe:
		percent = 0
		elapsed = 0.0
		duration = recipe.MakeTime/18.0

func advance(delta:float):
	if duration>0:
		elapsed += delta
		percent = mini(100,int(100.0*elapsed/duration))
		if percent==100:
			duration = 0.0

func finish():
	pending = false
	ready = true

func details() -> String:
	if not recipe:
		return ""
	var lines := PackedStringArray(["Tiêu hao %d · Kinh nghiệm +%d"%[recipe.Cost,recipe.ExpGain]])
	for row in recipe.ListProduceOut:
		var item:Dictionary = items.get(str(int(row.ItemTemplateID)),{})
		if item:
			lines.append("%s · %d%%"%[item.Name,row.Rate])
	for row in recipe.ListStuffRequest:
		var id := int(row.ItemTemplateID)
		if items.has(str(id)):
			lines.append("%s · %d/%d"%[items[str(id)].Name,quantity(id),row.Number])
	return "\n".join(lines)

func observe(session:Dictionary):
	energy = session.energy
	goods = session.goods if session.goods is Array else []
	skills = session.trades if session.trades is Dictionary else {}
	for event in session.production:
		if event==50058:
			begin()
		else:
			finish()

func status() -> Dictionary:
	var points := "Tinh lực %d · Hoạt lực %d"%[energy[1],energy[0]]
	var current := -1
	var threshold := 0
	if rank()>=0:
		var index:int = data.TotalExp.find_custom(func(row):return row.Level==rank()+1)
		threshold = int(data.TotalExp[index].Exp) if index>=0 else 0
		current = int(skills[category][3])
		points += " · Cấp %d"%rank()
	var label := "%d/%d"%[current,threshold] if threshold>0 else "Cấp tối đa"
	if current==-1:
		label = "N/A"
	return {"percent":percent,"summary":points,"experience":current,"threshold":threshold,
		"text":points+" · Kinh nghiệm "+label,"pending":pending,"ready":ready,"automatic":automatic}
