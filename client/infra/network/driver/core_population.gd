extends "res://infra/network/driver/population.gd"

var bridge:RefCounted
var announced := false

func _init():
	bridge = KtmPopulation.new()

func drain() -> Dictionary:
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
	changed = false
	stage.inserted = 0
	observed = []
	departed_npcs = []
	departed_points = []
	if not announced and result.units:
		print("KTM_POPULATION native SNAPSHOT")
		announced = true
	return result
