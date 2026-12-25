# Cửa của infra.
const Infra = preload("contract/infra.gd")
const Connection = preload("contract/connection.gd")
const Content = preload("contract/content.gd")
const Sound = preload("contract/sound.gd")
const Device = preload("contract/device.gd")
const Command = preload("contract/command.gd")
const Job = preload("contract/job.gd")
const Tiles = preload("contract/tiles.gd")
const Launch = preload("contract/launch.gd")
const Observation = preload("contract/observation.gd")

static func make() -> Infra:
	return preload("infra.gd").new()
