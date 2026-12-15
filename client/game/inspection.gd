extends RefCounted

const Presentation = preload("res://game/actors/presentation.gd")
const COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}

static func build(code:int,row:Dictionary,visuals:Dictionary,elements:Dictionary,items:Dictionary) -> Dictionary:
	if code not in [50099,111]:
		return {}
	var full := code==111
	var id:int = row.get(1 if full else 2,0)
	if id<=0:
		return {}
	var portrait:Dictionary = visuals.get("portraits",{}).get(str(row.get(24 if full else 25,0)),{})
	var school:Dictionary = visuals.get("factions",{}).get(str(row.get(4 if full else 5,0)),{})
	var element := int(school.get("Elemental",0))
	var title = row.get(2 if full else 3)
	var card := {
		"full":full,"id":id,"name":title if title else "",
		"level":row.get(5 if full else 7,0),"portrait":portrait.get("SpriteName",""),
		"school":school.get("Name",""),"color":COLORS.get(element,Color.WHITE),
		"guild":row.get(36,"") if row.get(36) and not full else "",
		"family":row.get(39,"") if row.get(39) and not full else "",
		"male":row.get(3 if full else 4,0)==0,"gear":{},"slots":{},"skin":{}
	}
	if not full:
		return card
	var series:Dictionary = elements.get(element,{})
	card.element = series.get("name","Vô")
	if not series:
		card.color = Color.WHITE
	if row.get(27):
		for item in row[27]:
			var position:int = item[3]
			if position>=0 and position<17:
				card.gear[position] = item
	if visuals.get("parts"):
		# The standing preview uses body, weapon, head and mantle. It never mounts.
		var ids := []
		for slot in [1,3,0,15]:
			ids.append(card.gear.get(slot,{}).get(2,-1))
		ids.append(-1)
		card.skin = Presentation.wardrobe(visuals.parts,items,card.male,ids,false)
	return card
