extends SceneTree

# Item tooltips from ktmcore gameplay/item_details ItemDetails against the
# GDScript record, on the real item, set, symbol, spell and faction tables:
# equipment with and without rolls, comparison cards, set pieces, the
# ornament unlock, enhancement, mounts, books with their skills, formations,
# signets, timed items, refining, shop prices and bylines.
const Details = preload("res://src/game/item_details.gd")
const DetailsOld = preload("../out/baseline/game/item_details.gd")
const Dates = preload("res://src/game/values.gd")
const RUNS := 1500

const SECTIONS := preload("res://src/ui/contract/panel_view.gd").SECTIONS
var tags := RegEx.create_from_string("<[a-zA-Z/].*?>")
var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("item details %s: %s != %s"%[label,str(actual).left(600),str(expected).left(600)])

# Các mục phải chứa đủ chữ của dãy dòng phẳng, không mất thông tin nào (KiemTheMobile#447). Dấu câu ngăn tên với giá trị được bỏ qua.
func bare(text:String) -> String:
	return tags.sub(text,"",true).replace(":","").replace(" ","").replace("\n","").replace("-","")

func complete(card:Dictionary,label:String):
	var shown := bare("".join(card.tags.map(func(tag): return tag.text)))
	for part in card.sections:
		expect(part.kind in SECTIONS,true,label+" kind")
		if part.kind!="compare":
			shown += bare(part.title+part.value+"".join(part.rows.map(func(line): return line.text+line.value)))
	# Dòng trống chỉ để cách quãng; tiêu đề "Yêu cầu trang bị" không có dòng nào bên dưới thì thẻ mới không vẽ.
	var required:bool = card.sections.any(func(part): return part.kind=="require")
	var missing:Array = card.lines.filter(func(line): return bare(line[0])!="" and not bare(line[0]) in shown and not in_wealth(line[0],card) and (required or line[0]!="Yêu cầu trang bị:"))
	expect(missing,[],label+" lines missing from the sections")
	expect(card.name,card.title+(" +%d"%card.forge if card.forge else ""),label+" title")

# Hàng "loại - khóa - bán - phân giải" thành nhãn, đứng trước mọi mục.
func in_wealth(text:String,card:Dictionary) -> bool:
	return bare(text)==bare("".join(card.tags.map(func(tag): return tag.text)))

func pick(rng:RandomNumberGenerator,values:Array):
	return values[rng.randi_range(0,values.size()-1)]

func json(world:ZIPReader,name:String):
	return JSON.parse_string(world.read_file(name).get_string_from_utf8())

func row(rng:RandomNumberGenerator,id:int,db:int,slot:int,now:int) -> Dictionary:
	var result := {1:db,2:id,3:slot,4:pick(rng,[0,0,1,5,10,16]),10:rng.randi_range(0,1),12:rng.randi_range(0,100),13:rng.randi_range(0,5)}
	if rng.randi_range(0,2):
		result[8] = pick(rng,["","rolled"])
	if rng.randi_range(0,3)==0:
		result[6] = Time.get_datetime_string_from_unix_time((now+rng.randi_range(-86400000,40*86400000))/1000)
	match rng.randi_range(0,4):
		0:
			result[14] = {}
		1:
			result[14] = {3:pick(rng,["","Người chế"])}
		2:
			result[14] = {0:pick(rng,["1|4","3|20","2|bad","x"]),1:pick(rng,["2|7","1"]),2:pick(rng,["240","300"])}
		3:
			result[14] = {0:str(rng.randi_range(1,10)),1:str(rng.randi_range(0,200)),2:"240",3:""}
	return result

func rolls(rng:RandomNumberGenerator) -> Dictionary:
	var result := {}
	for group in [1,3,5,7]:
		if rng.randi_range(0,4)==0:
			continue
		result[group] = rng.randi_range(0,6)
		var offsets := []
		for i in rng.randi_range(0,20):
			offsets.append(pick(rng,[-1,0,1,5,40,300]))
		result[group+1] = offsets
	return result

func _initialize():
	var world := ZIPReader.new()
	if world.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))!=OK:
		print("FAIL item details missing world data")
		quit(1)
		return
	var items:Dictionary = json(world,"items.json")
	var upgrades:Dictionary = json(world,"upgrades.json")
	var symbols:Dictionary = json(world,"symbols.json")
	var spells:Dictionary = json(world,"spells.json")
	var tables:Dictionary = json(world,"tables.json")
	var factions:Dictionary = json(world,"visuals.json").factions
	var tested := Details.new()
	var plain := DetailsOld.new()
	plain.mirror = null
	tested.setup(upgrades)
	plain.setup(upgrades)
	var by_type := {}
	for key in items:
		var item:Dictionary = items[key]
		by_type.get_or_add(int(item.get("DetailType",0)) if item.get("IsEquip",false) else -1,[]).append(int(key))
	var types := by_type.keys()
	var skill_ids:Array = spells.skills.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7313
	var now := Dates.milliseconds("2026-06-01T08:00:00")
	var lines := 0
	var compared := 0
	var kinds := {}
	var parts := {}
	for run in RUNS:
		var type:int = pick(rng,types)
		var id:int = pick(rng,by_type[type])
		kinds[type] = true
		var selected := row(rng,id,1000+run,pick(rng,[-1,-1,3,6,106]),now)
		# A book's level is a whole number in game data. Malformed signet pairs
		# stay in the other item types.
		if type==14 and selected.has(14) and selected[14].has(0):
			selected[14][0] = str(rng.randi_range(0,10))
		var worn := {}
		var owned := []
		for i in rng.randi_range(0,6):
			var other_type:int = pick(rng,[type,type,1,3,6,9,11,pick(rng,types)])
			var piece := row(rng,pick(rng,by_type[other_type]),2000+i,pick(rng,[0,1,2,3,4,5,6,7,8,9,106]),now)
			worn[piece[3]] = piece
			owned.append(piece)
		var context := {"now":now,"level":rng.randi_range(1,150),"faction":pick(rng,[-1,1,2,3,5,9]),"route":pick(rng,[-1,0,1,2]),
			"sex":rng.randi_range(-1,1),"wealth":rng.randi_range(0,90000000),"factions":factions,
			"reputation":tables.get("reputation",[]),"mantles":tables.get("mantles",[])}
		if rng.randi_range(0,2):
			context.spells = spells
		if rng.randi_range(0,1):
			context.owned = owned
		if rng.randi_range(0,1):
			context.standing = [[0,501,rng.randi_range(0,5)],[0,102,rng.randi_range(0,5)]]
		var generated := {}
		for value in [selected]+owned:
			if rng.randi_range(0,4):
				generated[value[1]] = rolls(rng)
		context.generated = generated
		var learned := []
		for i in rng.randi_range(0,4):
			learned.append({2:int(pick(rng,skill_ids)),3:rng.randi_range(1,20),6:rng.randi_range(0,3)})
		context.learned = learned
		var shop := {}
		if rng.randi_range(0,2)==0:
			var listing := {12:rng.randi_range(0,90000)}
			match rng.randi_range(0,4):
				0: listing[10] = rng.randi_range(1,500)
				1: listing[11] = pick(rng,[id,999999])
				2:
					listing[5] = pick(rng,[501,102,9999])
					listing[6] = rng.randi_range(1,4)
				3: listing[8] = rng.randi_range(1,8)
			shop = {"listing":listing,"currency":rng.randi_range(0,4)}
		var actual:Dictionary = tested.details(selected,worn,items,symbols,context,shop,["use"])
		var expected:Dictionary = plain.details(selected,worn,items,symbols,context,shop,["use"])
		for card in [actual.get("main",{}),actual.get("other",{})]:
			if card:
				for part in card.sections:
					parts[part.kind] = true
				complete(card,"type %d item %d"%[type,id])
				for key in ["title","forge","tags","sections","coin"]:
					card.erase(key)
		expect(actual,expected,"type %d item %d"%[type,id])
		if expected:
			compared += 1
			lines += expected.main.lines.size()
	if compared<1000 or lines<20000 or kinds.size()<10:
		push_error("item details covered %d cards, %d lines, %d types"%[compared,lines,kinds.size()])
		failures += 1
	expect(SECTIONS.filter(func(kind): return not parts.has(kind)),[],"section kinds never seen")
	if failures:
		print("FAIL item_details %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS item_details %s %d checks %d cards %d lines %d types"%[mode,checks,compared,lines,kinds.size()])
	quit()
