extends RefCounted

static func check(panel,inspect,model,glow):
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
	tables.glow = {"-1":{"EffectsBySeries":{"0":{"EffectsByLevel":{"5":{
		"StarColor":"#FFFFFF","StarAlpha":0.5,"BodyGlowColorFrom":"#000000","BodyGlowColorTo":"#FF0000",
		"BodyAlpha":0.75,"BodyGlowThreshold":20}}}}}}
	items["13"].merge({"Category":11,"DetailType":1,"IsEquip":true,"ListReqProp":[{"ReqPropType":5,"ReqPropValue":30}]})
	var role := {1:9,2:"Other",3:1,4:2,5:45,24:5,27:gear}
	packet = model.decode("role_data",model.encode("role_data",role))
	data = inspect.build(111,packet,tables,series,items)
	assert(data.gear.size()==17 and data.gear[3][2]==13 and data.gear[3][4]==5 and data.gear[3][13]==4)
	assert(data.skin=={"Armor":"Armor","Weapon":"Weapon","Head":"Hat","Mantle":"Cape","Rider":""})
	data.slots[3] = {"name":"Sample +5","color":Color.YELLOW,"count":1,"icon":[0,0,0,16,16],"units":19,"id":13,"source":data.gear[3]}
	inspect.prepare(data,items,{"level":29})
	assert(data.glow.category==11 and data.glow.to==Color(1,0,0,0.75))
	assert(data.slots[3].blocked and data.slots[3].tier==4 and not data.slots[3].has("actions"))
	panel.display(data,textures)
	assert(panel.role_id==9 and panel.character.text=="Other" and not panel.male)
	assert(not panel.family.visible and panel.element.visible and panel.element.text=="Fire")
	assert(panel.element.get_theme_color("font_color")==Color("ffac47") and panel.face.texture==portrait)
	assert(panel.equipment.size()==17 and panel.equipment[3].icon is AtlasTexture)
	panel.equipment[3].pressed.emit()
	assert(panel.selected.text=="Sample +5 × 1")
	var tip:Dictionary = panel.events.pop_front()
	assert(tip.op=="inspect_item" and tip.row==data.gear[3] and not tip.has("actions"))
	assert(panel.unopened.visible and panel.unopened.disabled and panel.unopened.locked)
	var occupied := {}
	for cell in panel.equipment+[panel.unopened]:
		assert(not occupied.has(cell.position) and Rect2(Vector2.ZERO,panel.size).encloses(cell.get_rect()))
		occupied[cell.position] = true
	var piece := [0,portrait,[0,0,16,16,-8,-16],9]
	var body := [1,portrait,[0,0,16,16,-8,-16],4]
	var left := [2,portrait,[0,0,16,16,-8,-16],8]
	var poses := [[body,piece],[body,piece,left]]
	var effects:Dictionary = glow.preview(poses,data.glow)
	assert(effects.frames[0].size()==1 and effects.frames[1].size()==2)
	assert(effects.frames[0][1].mesh!=effects.frames[1][1].mesh)
	assert(is_equal_approx(effects.frames[1][2].ready,0.45) and piece.size()==4)
	panel.animate(poses,effects)
	assert(panel.frame==0 and panel.scale_factor>0)
	panel._process(0.25)
	assert(panel.frame==1)
	panel._process(0.25)
	assert(panel.frame==1 and panel.repeat_wait)
	panel._process(0)
	assert(panel.frame==0)
	panel._process(1.0)
	assert(panel.frame==1)
	panel._process(0.25)
	panel.animate(poses,effects)
	assert(panel.frame==0 and not panel.repeat_wait)
	# A late frame introduces the left sprite after the predicted start.
	# The right hand is already lit, while the left still waits 200 ms.
	panel._process(0.6)
	assert(panel.frame==1 and panel.glow_ready(1) and not panel.glow_ready(2))
	panel._process(0.199)
	assert(not panel.glow_ready(2))
	panel._process(0.001)
	assert(panel.glow_ready(2))
	panel._process(0.1)
	panel._process(0.0)
	panel._process(0.25)
	assert(panel.frame==1 and panel.glow_ready(2))
	panel.animate(poses,effects)
	assert(not panel.glow_ready(1) and is_equal_approx(effects.frames[1][2].ready,0.45))
	var mini:Dictionary = inspect.build(50099,basic,tables,series,items)
	panel.display(mini,textures)
	assert(panel.role_id==7 and panel.equipment[0].visible==false and not panel.material)
	panel.display(inspect.build(111,{1:90},tables,series,items),textures)
	assert(panel.role_id==7)
	tables.portraits["6"] = {"SpriteName":"fresh"}
	textures.fresh = ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))
	panel.portrait(9,6,tables,textures)
	assert(panel.face.texture==portrait)
	panel.close.pressed.emit()
	assert(panel.role_id==9 and panel.face.texture==textures.fresh and panel.material and panel.frames==poses)
	panel.close.pressed.emit()
	assert(not panel.material and not panel.effects)
	panel.display(mini,textures)
	panel.display(data,textures)
	assert(panel.role_id==9)
	panel.close.pressed.emit()
	assert(panel.role_id==7 and not panel.unopened.visible)
	panel.portrait(7,6,tables,textures)
	assert(panel.face.texture==textures.fresh)
	panel.close.pressed.emit()
	assert(not panel.frames and not panel.skin and not panel.is_processing())
	assert(not panel.equipment[3].icon and panel.selected.text.is_empty())
	panel.display(inspect.build(111,{1:10,2:"Empty",27:null},tables,series,items),textures)
	assert(panel.element.text=="Vô" and not panel.face.texture and panel.equipment[3].disabled)
	panel.close.pressed.emit()
	assert(inspect.build(111,{},tables,series,items).is_empty())
	print("PASS 50099/111, independent dialogs, 17 slots, tooltip, avatar updates, preview cycle, glow and reset")
