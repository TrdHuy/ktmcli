extends "res://infra/network/driver/population.gd"

var mode := str(ProjectSettings.get_setting("ktmcore/population","script"))
var bridge:RefCounted
var announced := false

func _init():
	if mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmPopulation"):
			bridge = ClassDB.instantiate(&"KtmPopulation")
		if not bridge:
			push_error("KTM_POPULATION missing extension")

func drain() -> Dictionary:
	if not bridge:
		return super.drain()
	if not changed:
		return {}
	var result:Dictionary = bridge.snapshot(residents,stage.live,plants.rows,areas.rows,stage.inserted)
	# Debug watches carry raw packets, including monsters removed before their
	# frame slot. They are independent of the live entities in the snapshot.
	if observed:
		result.observed = observed
	# Removal order decides slot reuse in the field. The snapshot keeps only
	# survivors, so carry the departures recorded by the shared receiver.
	if departed_npcs:
		result.departed_npcs = departed_npcs.duplicate()
	if departed_points:
		result.departed_points = departed_points.duplicate()
	if mode=="compare":
		var original := super.drain()
		if original!=result:
			push_error("KTM_POPULATION mismatch snapshot")
		result = original
	else:
		changed = false
		stage.inserted = 0
		observed = []
		departed_npcs = []
		departed_points = []
	if not announced and result.units:
		print("KTM_POPULATION ",mode," SNAPSHOT")
		announced = true
	return result
