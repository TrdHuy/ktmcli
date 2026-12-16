extends SceneTree

const Core = preload("res://game/forge_core.gd")
const Forge = preload("res://infra/network/driver/forge.gd")
const Crystals = preload("res://game/crystals.gd")

func _initialize():
	await process_frame
	assert(Core.mode in ["script","compare","native"])
	assert((Core.bridge()!=null)==(Core.mode!="script"))
	preload("res://tests/enhance.gd").run(root,preload("res://game/enhance.gd"),preload("res://ui/enhance.gd"),
		preload("res://infra/network/driver/forge_notice.gd"),Forge)
	preload("res://tests/equip_level_up.gd").run(root,preload("res://game/equip_level_up.gd"),
		preload("res://ui/equip_level_up.gd"),Forge)
	preload("res://tests/signet.gd").run(root,preload("res://game/signet.gd"),preload("res://ui/signet.gd"),
		preload("res://infra/network/driver/goods_notice.gd"),Forge,preload("res://infra/network/driver/proto.gd"))
	check_stones()
	if "--catalog" in OS.get_cmdline_user_args():
		var zip := ZIPReader.new()
		assert(zip.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
		var items:Dictionary = JSON.parse_string(zip.read_file("items.json").get_string_from_utf8())
		zip.close()
		preload("res://tests/crystals.gd").run(root,Crystals,preload("res://ui/crystals.gd"),Forge,items)
	assert(Core.mismatches==0)
	print("PASS forge ",Core.mode)
	quit()

func check_stones():
	var items := {}
	for level in range(1,13):
		for bound in 2:
			var id := level*2+bound
			items[str(id)] = {"Category":0,"Genre":18,"DetailType":1,"ParticularType":1,
				"Level":level,"BindType":bound,"ItemValue":100*(1<<(level-1))}
	var mixer := Crystals.new()
	mixer.load_items(items)
	var a := {1:9876543210,2:2,4:0,10:0}
	var b := {1:6,2:3,4:0,10:1}
	assert(mixer.add(a)=="" and mixer.add(b)=="")
	assert(mixer.combine([a,b],false)=={"fee":20,"low":5,"high":7,"lo":100,"hi":0})
	assert(mixer.order(20,19).has("warning"))
	assert(mixer.order(0,20)=={"command":50048,"stones":[a[1],b[1]],"currency":0})
	mixer.bound = false
	assert(mixer.order(20,0).currency==1)
	assert(mixer.combine([{2:24,10:0}],false).hi==1)
	var stone := {1:71,2:22,4:0,10:0}
	var gear := {1:72,2:31,4:10,10:0}
	items["31"] = {"Genre":1,"Category":0,"DetailType":1,"ItemValue":0,"IsEquip":true}
	var prices := {"List_Enhance_Value":[{"EnhanceTimes":10,"Value":102400}],
		"List_Equip_Type_Rate":[{"EquipType":1,"Value":150}]}
	for mode in [-1,-2]:
		var model := Crystals.new()
		var row := gear if mode==-1 else stone
		assert(model.configure("UISplitEquipCrystalStones" if mode==-1 else "UISplitCrystalStone",[10,80],items,prices))
		assert(model.order(0,0).has("warning") and model.add(row)=="")
		assert(not model.preview.is_empty())
		assert(model.order(0,0)=={"command":50049,"currency":mode,"item":row[1]})
	var refine := Crystals.new()
	assert(refine.configure("UIEquipRefineToFS",null,items,{}))
	assert(refine.order(0,0).has("warning"))
	refine.slots[0] = gear
	assert(refine.order(0,0)=={"command":50138,"item":72})
	var item := {"DetailType":17,"MakeCost":150000,"IsEquip":true}
	var now := preload("res://game/math/values.gd").milliseconds("2025-01-01T00:00:00")
	assert(Crystals.refined({4:0,6:"2025-01-01 23:59:59"},item,now)==null)
	assert(Crystals.refined({4:0,6:"2025-01-03 00:00:00"},item,now)==10)
	item.DetailType = 1
	item.Level = 7
	assert(Crystals.refined({4:0,10:0,14:{3:"Maker"}},item,now)==150)
	assert(Crystals.refined({4:0,10:1,14:{3:"Maker"}},item,now)==null)
