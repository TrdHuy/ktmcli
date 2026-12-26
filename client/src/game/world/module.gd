# Cửa của world.
const Ground = preload("contract/ground.gd")
const Trip = preload("contract/trip.gd")

static func make() -> Ground:
	return preload("ground.gd").new()

static func make_trip() -> Trip:
	return preload("trip.gd").new()
