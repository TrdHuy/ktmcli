extends RefCounted

const Endpoint = preload("res://infra/network/endpoint.gd")

# An invalid origin yields an empty origin: downloads and sign-in then fail
# visibly instead of silently falling back to a different server.
static func read() -> Dictionary:
	var parsed := Endpoint.parse(Endpoint.origin())
	if parsed.is_empty():
		push_error("KTM_ENDPOINT invalid origin")
	return {"origin":parsed.get("base",""), "app_version":1}
