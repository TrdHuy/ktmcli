extends RefCounted

var factions := {}
var elements := {}

func _init():
	for i in 6:
		factions[str(i+10)] = {"Name":"School%d"%i,"Elemental":i}
		if i>0:
			elements[i] = {"name":"Type%d"%i}

func compare(row:Dictionary,card,target,palettes:Array):
	var id := int(row.id)
	var element:int = target.element(factions,id)
	var defeats:Array = KtmEquipment.new().tables().DEFEATS
	if row.has("other"):
		var other:int = target.element(factions,int(row.other))
		assert((defeats[element]==other)==row.beats)
		return
	assert(element==row.element)
	var visuals := {"factions":factions}
	var short:Dictionary = card.build(50099,{2:1,5:id},visuals,elements,{})
	assert(short.school==row.name and short.color==Color(row.school))
	for palette in palettes:
		assert(palette.get(element,Color.WHITE)==short.color)
	var full:Dictionary = card.build(111,{1:1,4:id},visuals,{} if row.missing else elements,{})
	assert(full.school==row.name and full.element==row.title and full.color==Color(row.series))
