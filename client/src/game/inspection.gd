extends RefCounted

const BagItems = preload("res://game/bag_items.gd")
const Glow = preload("res://game/actors/equipment_glow.gd")
const Presentation = preload("res://game/actors/presentation.gd")
const COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}

static func build(code:int,row:Dictionary,visuals:Dictionary,elements:Dictionary,items:Dictionary) -> Dictionary:
	var card:Dictionary
	card = ClassDB.class_call_static(&"KtmInspection",&"build",code,row,visuals,elements)
	if card.get("full",false):
		appearance(card,visuals,items)
	return card

# Both data paths share the client-owned glow and wardrobe tables.
static func appearance(card:Dictionary,visuals:Dictionary,items:Dictionary):
	var weapon:Dictionary = card.gear.get(3,{})
	var item:Dictionary = items.get(str(weapon.get(2,-1)),{})
	if item and visuals.get("glow"):
		var category := int(item.get("Category",-1))
		card.glow = Presentation.style(visuals.glow,category,weapon.get(13,0),weapon.get(4,0))
		card.glow.category = category
	if visuals.get("parts"):
		# The standing preview uses body, weapon, head and mantle. It never mounts.
		var ids := []
		for slot in [1,3,0,15]:
			ids.append(card.gear.get(slot,{}).get(2,-1))
		ids.append(-1)
		card.skin = Presentation.wardrobe(visuals.parts,items,card.male,ids,false)

static func prepare(card:Dictionary,items:Dictionary,context:Dictionary):
	if not card.get("full",false):
		return
	BagItems.decorate(card,items,context)
	for cell in card.slots.values():
		cell.erase("actions")

# Compile immutable draw data for one standing cycle, leaving shared wardrobe frames untouched.
static func preview(poses:Array,style:Dictionary) -> Dictionary:
	if not Glow.enabled(style) or poses.is_empty():
		return {}
	var effect := Glow.new()
	var starts := {}
	var frames := []
	effect.time = Glow.DELAY
	for index in poses.size():
		var pose:Array = poses[index]
		var layers := {}
		effect.prepare(effect.active,index,style,pose)
		for i in pose.size():
			var part:Array = pose[i]
			if part.size()<4 or not effect.active[index].layers.has(part[3]):
				continue
			var state:Dictionary = effect.active[index].layers[part[3]]
			state.start = 0.0
			var mesh := effect.batch(index,part,Vector2.ZERO,Color.WHITE)
			if mesh:
				var ready:float = starts.get_or_add(part[3],Glow.DELAY+index*0.5/poses.size())
				layers[i] = {"mesh":mesh,"ready":ready}
		frames.append(layers)
	return {"material":effect.material,"frames":frames} if starts else {}
