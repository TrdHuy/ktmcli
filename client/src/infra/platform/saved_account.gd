extends RefCounted

# LoadSavedAccountInfo.cs fills the login form on startup and writes the account
# again after VerifyAccount succeeds while "Ghi nhớ tài khoản" is on. Unity's
# file format leaves the first 136 bytes in clear text, so a short account is
# readable. Here the file only ever holds data sealed by Android Keystore.
# Platforms without such a key store hide the option and save nothing.
const PATH := "user://account.bin"
const LIMIT := 4096

var vault = preload("res://infra/platform/android_secret.gd")
var path := PATH
var wanted := false

func supported() -> bool:
	return vault.available()

func read() -> Dictionary:
	if not supported() or not FileAccess.file_exists(path):
		return {}
	var sealed := FileAccess.get_file_as_bytes(path)
	var plain:PackedByteArray = vault.open(sealed) if sealed.size()<=LIMIT else PackedByteArray()
	var parser := JSON.new()
	var value = parser.data if not plain.is_empty() and parser.parse(plain.get_string_from_utf8())==OK else null
	plain.fill(0)
	if value is Dictionary and value.get("user") is String and value.get("password") is String:
		return {"user":value.user,"password":value.password}
	# A damaged file or a key that Android dropped can never be opened again.
	erase()
	return {}

# Called once the account service accepted this exact account.
func accepted(user:String,password:String):
	if not supported():
		return
	if not wanted:
		erase()
		return
	var plain := JSON.stringify({"user":user,"password":password}).to_utf8_buffer()
	var sealed:PackedByteArray = vault.seal(plain)
	plain.fill(0)
	if sealed.is_empty() or sealed.size()>LIMIT:
		erase()
		return
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file:
		file.store_buffer(sealed)

func erase():
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
