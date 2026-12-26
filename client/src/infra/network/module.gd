# Cửa của network.
const Gateway = preload("contract/gateway.gd")
const Speech = preload("contract/speech.gd")
const Trace = preload("contract/trace.gd")

static func make() -> Gateway:
	return preload("gateway.gd").new()
