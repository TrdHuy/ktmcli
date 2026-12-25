extends RefCounted

# MainGame.cs:138 sends SystemInfo.deviceUniqueIdentifier with every login and
# role entry, and the server counts role creation per device with it. Unity
# returns a 32 digit hash, so the raw system identifier never leaves the device.
const STORE := "user://device_id"
const LENGTH := 32

static var cached := ""

static func current() -> String:
	if cached.is_empty():
		cached = resolve(system_id(),STORE)
	return cached

static func system_id() -> String:
	return "" if OS.has_feature("web") else OS.get_unique_id()

static func valid(value:String) -> bool:
	return value.length()==LENGTH and value.is_valid_hex_number() and value==value.to_lower()

# Browsers and some emulators expose no identifier. Keep one random value per
# installation there instead of sending the same constant for everyone.
static func resolve(identifier:String,path:String) -> String:
	if not identifier.is_empty():
		return identifier.md5_text()
	var saved := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	if valid(saved):
		return saved
	var created := Crypto.new().generate_random_bytes(LENGTH/2).hex_encode()
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file:
		file.store_string(created)
	return created
