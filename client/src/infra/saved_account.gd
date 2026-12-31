extends RefCounted

# LoadSavedAccountInfo.cs fills the login form on startup and writes the account
# again after VerifyAccount succeeds while "Ghi nhớ tài khoản" is on. Unity's
# file format leaves the first 136 bytes in clear text, so a short account is
# readable. Here the file only ever holds data sealed by Android Keystore.
# Platforms without such a key store hide the option and save nothing.
#
# Nhiều tài khoản, mới dùng nhất đứng đầu (KiemTheMobile#433). Bản cũ chỉ giữ một tài khoản, đọc được như danh sách một dòng.
# rows() là bản không có mật khẩu, giữ trong bộ nhớ; mật khẩu chỉ được mở ra đúng lúc cần.
const PATH := "user://account.bin"
const LIMIT := 16384
const MOST := 10
const LAST := ["server","name","level","faction","sex"]

var vault = preload("android_secret.gd")
var path := PATH
var wanted := false
var shown:Array
var loaded := false

func supported() -> bool:
	return vault.available()

func read() -> Dictionary:
	var list := unseal()
	return {"user":list[0].user,"password":list[0].password} if list else {}

func password(user:String) -> String:
	for row in unseal():
		if row.user==user:
			return row.password
	return ""

# Cùng một mảng cho tới khi danh sách đổi.
func rows() -> Array:
	if not loaded:
		publish(unseal())
	return shown

# Called once the account service accepted this exact account.
func accepted(user:String,password_:String):
	if not supported():
		return
	var list := unseal()
	var row := {}
	for old in list:
		if old.user==user:
			row = old
	list.erase(row)
	if wanted:
		row.merge({"user":user,"password":password_},true)
		list.push_front(row)
	save(list.slice(0,MOST))

# Lần chơi gần nhất của tài khoản vừa đăng nhập.
func played(user:String,last:Dictionary):
	var list := unseal()
	for row in list:
		if row.user==user:
			for key in LAST:
				if last.has(key):
					row[key] = last[key]
			save(list)
			return

func forget(user:String):
	var list := unseal()
	var kept := list.filter(func(row): return row.user!=user)
	if kept.size()!=list.size():
		save(kept)

func unseal() -> Array:
	if not supported() or not FileAccess.file_exists(path):
		return []
	var sealed := FileAccess.get_file_as_bytes(path)
	var plain:PackedByteArray = vault.open(sealed) if sealed.size()<=LIMIT else PackedByteArray()
	var parser := JSON.new()
	var value = parser.data if not plain.is_empty() and parser.parse(plain.get_string_from_utf8())==OK else null
	plain.fill(0)
	var list = value.get("accounts",[value]) if value is Dictionary else null
	if list is Array and list.all(func(row): return row is Dictionary and row.get("user") is String and row.get("password") is String):
		return list
	# A damaged file or a key that Android dropped can never be opened again.
	erase()
	return []

func save(list:Array):
	if list.is_empty():
		erase()
		return
	var plain := JSON.stringify({"accounts":list}).to_utf8_buffer()
	var sealed:PackedByteArray = vault.seal(plain)
	plain.fill(0)
	if sealed.is_empty() or sealed.size()>LIMIT:
		erase()
		return
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file:
		file.store_buffer(sealed)
	publish(list)

func publish(list:Array):
	loaded = true
	shown = list.map(func(row):
		var line := {"user":row.user,"ready":true}
		for key in LAST:
			if row.has(key):
				line[key] = row[key]
		return line)

func erase():
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	publish([])
