extends SceneTree

const Assets = preload("res://src/infra/content/asset_loader.gd")
const Presentation = preload("res://src/game/actors/presentation.gd")
const Meters = preload("res://src/ui/hud/meters.gd")
const Target = preload("res://src/ui/monster_face.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var source := ZIPReader.new()
	assert(source.open(OS.get_cmdline_user_args()[0])==OK)
	var data := Assets.visuals(source.read_file("visuals.json"))
	var types := Presentation.elements(data.elements)
	var loader := Assets.new()
	var icons := {}
	var target := Target.new()
	root.add_child(target)
	# XML order places Earth third, while the protocol assigns Earth to 5.
	var keys := ["Metal","Wood","Water","Fire","Earth"]
	for i in keys.size():
		var id := i+1
		var row:Dictionary = data.elements[keys[i]]
		assert(types[id].type==id and types[id].name==row.Name)
		assert(types[id].icons==[row.SmallImage,row.NormalImage,row.BigImage])
		for key in types[id].icons:
			icons[key] = loader.texture(source,key)
			assert(icons[key] and icons[key].get_width()>0 and icons[key].get_height()>0)
		var schools := {"7":{"ID":7,"Elemental":id}}
		assert(Meters.element_icon(7,schools,types)==row.NormalImage)
		target.display(23,{23:{1:23,2:"NPC",3:1,4:id,5:12,9:1,10:2}},types,icons,250*id,true,true)
		assert(target.icon.texture==icons[row.BigImage] and target.element.text==row.Name)
	assert(icons.size()==15 and Meters.element_icon(0,{},types)=="")
	target.free()
	source.close()
	print("PASS five elements, HUD, target changes and 15 sprites")
	quit()
