# Cửa của world.
const Ground = preload("contract/ground.gd")
const Trip = preload("contract/trip.gd")
const Water = preload("contract/water.gd")

static func make() -> Ground:
	return preload("ground.gd").new()

static func make_trip() -> Trip:
	return preload("trip.gd").new()

static func make_water() -> Water:
	return preload("water.gd").new()
