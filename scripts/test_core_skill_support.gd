extends SceneTree

const Spells = preload("res://src/game/spells.gd")

static func column(value:int) -> Array:
	var values := []
	values.resize(100)
	values.fill(value)
	return [0,1,values]

func _initialize():
	var mode := "native"
	var defs := {"64":{"RawPropertiesConfig":"base"}}
	var curves := {"base":{"1286":{"1":column(120)}}}
	curves.base["1286"]["1"][2][1] = 151
	var enchants := {}
	for row in [[828,28,50,0,0],[1203,1,20,3,1]]:
		var key := str(row[0])
		defs[key] = {"RawPropertiesConfig":key,"FactionID":row[3],"SubID":row[4]}
		curves[key] = {"221":{"1":column(row[1]),"2":column(1)}}
		enchants[str(row[1])] = {"related":{"64":{"1286":{"1":column(row[2])}}}}
	var plain = preload("../out/baseline/game/spells.gd").new({"skills":defs,"curves":curves,"enchant":enchants})
	var book := Spells.new({"skills":defs,"curves":curves,"enchant":enchants})
	var learned := [{2:64,3:1},{2:828,3:1},{2:1203,3:1}]
	for attempt in 3:
		learned.reverse()
		var bonus := book.support(learned,3,1)
		assert(bonus==plain.script_support(learned,3,1))
		for level in [1,2]:
			var props := book.properties(64,level)
			Spells.merge_values(props,bonus[64].props)
			assert(props[1286].values[0]==[190,221][level-1])
		assert(book.support(learned,3,2)[64].props[1286].values[0]==50)
		assert(book.enchant(28,64,1)[1286].values[0]==50)
		assert(book.enchant(1,64,1)[1286].values[0]==20)
	print("PASS native skill support 190/221 ",mode)
	quit()
