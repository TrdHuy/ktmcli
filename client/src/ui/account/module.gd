# Cửa của account. Ba màn không biết nhau; ui đặt chúng vào đúng lớp.
const Entry = preload("contract/entry.gd")
const Servers = preload("contract/servers.gd")
const Access = preload("contract/access.gd")
const Quick = preload("contract/quick.gd")

static func make() -> Entry:
	return preload("entry.gd").new()

static func make_servers() -> Servers:
	return preload("servers.gd").new()

static func make_access() -> Access:
	return preload("access.gd").new()

static func make_quick() -> Quick:
	return preload("quick.gd").new()
