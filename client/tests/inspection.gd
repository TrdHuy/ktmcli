extends RefCounted

static func check(panel,inspect,model):
	var portrait := ImageTexture.create_from_image(Image.create(32,32,false,Image.FORMAT_RGBA8))
	var textures := {"face":portrait,"items0":portrait}
	var tables := {"portraits":{"5":{"SpriteName":"face"}},"factions":{"2":{"Name":"School","Elemental":4}},
		"parts":{"FemaleArmor":{"3":"Armor"},"FemaleWeapon":{"4":"Weapon"},"FemaleHead":{"2":"Hat"},"FemaleMantle":{"5":"Cape"},"Rider":{"6":"Horse"}}}
	var series := {4:{"name":"Fire"}}
	var items := {"10":{"ResFemale":2},"11":{"ResFemale":3},"13":{"ResFemale":4},"25":{"ResFemale":5},"20":{"ResMale":6}}
	var basic := {2:7,3:"Guest",4:0,5:2,7:22,25:5,36:"Guild",39:"Family"}
	var packet = model.decode("role_data_mini",model.encode("role_data_mini",basic))
	var data:Dictionary = inspect.build(50099,packet,tables,series,items)
	panel.display(data,textures)
	assert(panel.visible and panel.face.texture==portrait and panel.role_id==7)
	assert(panel.character.text=="Guest" and panel.level.text=="Cấp 22")
	assert(panel.faction.text=="School" and panel.faction.get_theme_color("font_color")==Color("ffac47"))
	assert(panel.family.text.contains("Family") and panel.guild.text.contains("Guild"))
	assert(not panel.equipment[0].visible and not panel.element.visible)
	panel.display(inspect.build(50099,{2:8,3:"Duplicate"},tables,series,items),textures)
	assert(panel.role_id==7)
	panel.close.pressed.emit()
	assert(not panel.visible and not panel.face.texture)
	var gear := [{2:99,3:3},{2:51,3:-1},{2:49,3:17}]
	for i in 17:
		gear.append({2:i+10,3:i,4:5,13:4})
	var role := {1:9,2:"Other",3:1,4:2,5:45,24:5,27:gear}
	packet = model.decode("role_data",model.encode("role_data",role))
	data = inspect.build(111,packet,tables,series,items)
	assert(data.gear.size()==17 and data.gear[3][2]==13 and data.gear[3][4]==5 and data.gear[3][13]==4)
	assert(data.skin=={"Armor":"Armor","Weapon":"Weapon","Head":"Hat","Mantle":"Cape","Rider":""})
	data.slots[3] = {"name":"Sample +5","color":Color.YELLOW,"count":1,"icon":[0,0,0,16,16]}
	panel.display(data,textures)
	assert(panel.role_id==9 and panel.character.text=="Other" and not panel.male)
	assert(not panel.family.visible and panel.element.visible and panel.element.text=="Fire")
	assert(panel.element.get_theme_color("font_color")==Color("ffac47") and panel.face.texture==portrait)
	assert(panel.equipment.size()==17 and panel.equipment[3].icon is AtlasTexture)
	panel.equipment[3].pressed.emit()
	assert(panel.selected.text=="Sample +5 × 1")
	var piece := [0,portrait,[0,0,16,16,-8,-16]]
	panel.animate([[piece],[piece]])
	assert(panel.frame==0 and panel.scale_factor>0)
	panel._process(0.25)
	assert(panel.frame==1)
	panel._process(0.25)
	assert(panel.frame==0)
	panel.close.pressed.emit()
	assert(not panel.frames and not panel.skin and not panel.is_processing())
	assert(not panel.equipment[3].icon and panel.selected.text.is_empty())
	panel.display(inspect.build(111,{1:10,2:"Empty",27:null},tables,series,items),textures)
	assert(panel.element.text=="Vô" and not panel.face.texture and panel.equipment[3].disabled)
	panel.close.pressed.emit()
	assert(inspect.build(111,{},tables,series,items).is_empty())
	print("PASS player details, equipment slots, portrait, preview cycle, duplicate and reset")
