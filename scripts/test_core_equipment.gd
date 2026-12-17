extends SceneTree

# Equipment rules from ktmcore gameplay/pickup equipment against the GDScript
# record, over every detail type, activation index, series pair, star tier
# and a set of item labels, plus the series cycle tables.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Equipment = preload("res://game/equipment.gd")

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("equipment %s: %s != %s"%[label,actual,expected])

func _initialize():
	for detail in range(-3,25):
		expect(Equipment.slot(detail),Equipment.script_slot(detail),"slot %d"%detail)
	for index in range(-3,16):
		expect(Equipment.activation(index),Equipment.script_activation(index),"activation %d"%index)
	for series in [Equipment.FEEDS,Equipment.DEFEATS,Equipment.FED_BY,Equipment.DEFEATED_BY,[]]:
		for source in range(-2,8):
			for target in range(-1,7):
				expect(Equipment.fits(series,source,target),Equipment.script_fits(series,source,target),"fits %s %d %d"%[series,source,target])
	for units in range(-30,40):
		expect(Equipment.tier(units),Equipment.script_tier(units),"tier %d"%units)
	for item in [{"ItemID":1,"Name":"Kiếm Ỷ Thiên","ItemValue":120},{"ItemID":-5,"Name":"","ItemValue":0},
			{"ItemID":2147483647,"Name":"A%sB","ItemValue":9007199254740991},{"ItemID":7,"Name":"x","ItemValue":-3}]:
		expect(Equipment.label(item),Equipment.script_label(item),"label %s"%item)
	if mode!="script":
		var tables:Dictionary = Core.stateless("gameplay",&"KtmEquipment").tables()
		for name in tables:
			expect(tables[name],(Equipment as Script).get_script_constant_map()[name],"table "+name)
		expect(tables.size(),4,"tables")
	if failures:
		print("FAIL equipment %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS equipment %s %d checks"%[mode,checks])
	quit()
