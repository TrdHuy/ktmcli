# Cửa của client.
const Client = preload("contract/client.gd")
const Snapshot = preload("contract/snapshot.gd")

static func make() -> Client:
	return preload("client_app.gd").new()
