extends SceneTree

# The remember option end to end, with a vault that runs on the desktop. Android
# Keystore itself is checked on a device by scripts/tablet_keystore.sh.
const Saved = preload("res://src/infra/saved_account.gd")
const Client = preload("parts/client_scene.gd")
const Secret = preload("res://src/infra/android_secret.gd")
const Services = preload("res://src/infra/services.gd")
const PATH := "user://account_test.bin"

class Vault:
	extends RefCounted
	var enabled := true
	var lost := false
	var refuse := false
	func available() -> bool:
		return enabled
	func seal(plain:PackedByteArray) -> PackedByteArray:
		var out := plain.duplicate()
		for i in out.size():
			out[i] ^= 0x5a
		return PackedByteArray() if refuse else PackedByteArray([1,2,3])+out
	func open(sealed:PackedByteArray) -> PackedByteArray:
		return PackedByteArray() if lost else seal(sealed.slice(3)).slice(3)

# Only the two account calls are answered here. Nothing reaches a network.
class Driver extends "res://src/infra/network/driver.gd":
	var uid_reply := "7"
	func configure() -> bool:
		settings = {"login_marker":"a","verify_marker":"b","forwards":{}}
		return true
	func fetch_sdk(_path:String,_type:String,_payload:PackedByteArray) -> PackedByteArray:
		return PackedByteArray()
	func post(path:String,_type:String,_payload:PackedByteArray) -> Dictionary:
		if path=="LoginSDK.aspx":
			return {3:"mock".to_utf8_buffer()}
		return {1:uid_reply.to_utf8_buffer(),2:"sdk".to_utf8_buffer(),3:1,4:"0".to_utf8_buffer(),5:"mock".to_utf8_buffer()}

# Đổi màn như một khung hình của client.
func show(scene,phase:String):
	scene.link.phase = phase
	scene.wait_login()

# Nhiều tài khoản: thứ tự, lần chơi gần nhất, xóa một dòng, giới hạn, và tệp của bản cũ.
func check_many(store,vault):
	store.wanted = true
	for i in 12:
		store.accepted("u%d"%i,"p%d"%i)
	assert(store.rows().size()==Saved.MOST and store.rows()[0].user=="u11" and store.read()=={"user":"u11","password":"p11"})
	assert(store.password("u5")=="p5" and store.password("u0")=="" and store.password("lạ")=="")
	store.played("u5",{"server":"S1","name":"A","level":9,"faction":2,"sex":1,"assigned":true})
	store.accepted("u5","mới")
	var rows:Array = store.rows()
	assert(rows[0].user=="u5" and rows[0].server=="S1" and rows[0].level==9 and rows.size()==Saved.MOST and is_same(rows,store.rows()))
	assert(rows.all(func(row): return row.ready and not row.has("password") and not row.has("assigned")))
	store.forget("u5")
	assert(store.password("u5")=="" and store.rows().size()==Saved.MOST-1 and store.password("u6")=="p6")
	var fresh := Saved.new()
	fresh.vault = vault
	fresh.path = PATH
	assert(fresh.rows()==store.rows())
	var file := FileAccess.open(PATH,FileAccess.WRITE)
	file.store_buffer(vault.seal(JSON.stringify({"user":"cũ","password":"p"}).to_utf8_buffer()))
	file.close()
	fresh = Saved.new()
	fresh.vault = vault
	fresh.path = PATH
	assert(fresh.rows()==[{"user":"cũ","ready":true}] and fresh.password("cũ")=="p")
	store.erase()
	assert(store.rows().is_empty() and not FileAccess.file_exists(PATH))

func _initialize():
	verify.call_deferred()

func verify():
	assert(not Secret.available() and not Saved.new().supported())
	var store := Saved.new()
	var vault := Vault.new()
	store.vault = vault
	store.path = PATH
	store.erase()
	assert(store.read().is_empty())

	var scene := Client.new()
	root.add_child(scene)
	scene.infra.services.accounts = store
	scene.launch.remembers = true
	var form = scene.view.form.form
	assert(form.remember.button_pressed and form.remember.text=="Ghi nhớ tài khoản")
	show(scene,"guest")
	assert(form.user.text.is_empty())

	var driver := Driver.new()
	root.add_child(driver)
	var sign := func(user:String,password:String):
		form.user.text = user
		form.password.text = password
		form.submit()
		var event:Dictionary = form.drain()[-1]
		store.wanted = event.remember
		await driver.login(event.user,event.password)
		var login:Array = driver.take_login()
		if login:
			store.accepted(login[0],login[1])

	# A refused password is never stored.
	driver.uid_reply = "-1"
	await sign.call("tên:một","mật \"khẩu\" <&>")
	assert(not FileAccess.file_exists(PATH))
	driver.uid_reply = "7"
	await sign.call("tên:một","mật \"khẩu\" <&>")
	assert(FileAccess.file_exists(PATH))
	var raw := FileAccess.get_file_as_bytes(PATH)
	assert(raw.get_string_from_ascii().find("user")<0)

	# The fields are cleared after login and filled again when the form opens,
	# not while an attempt is running.
	show(scene,"authenticating")
	show(scene,"servers")
	assert(form.user.text.is_empty() and form.password.text.is_empty())
	show(scene,"guest")
	assert(form.user.text=="tên:một" and form.password.text=="mật \"khẩu\" <&>")
	form.user.text = "khác"
	show(scene,"authenticating")
	show(scene,"guest")
	assert(form.user.text=="khác")

	# Switching the option off forgets the account at the next accepted login.
	form.remember.button_pressed = false
	assert(not store.read().is_empty())
	await sign.call("b","c")
	# Bỏ dấu chỉ quên đúng tài khoản vừa đăng nhập, không đụng tài khoản khác (KiemTheMobile#433).
	assert(store.read().user=="tên:một")
	await sign.call("tên:một","mật")
	assert(not FileAccess.file_exists(PATH) and store.read().is_empty())
	check_many(store,vault)

	# Unusable data is removed instead of being shown or retried forever.
	for broken in ["lost","garbage","large"]:
		store.wanted = true
		store.accepted("a","b")
		assert(store.read()=={"user":"a","password":"b"})
		vault.lost = broken=="lost"
		if broken!="lost":
			var file := FileAccess.open(PATH,FileAccess.WRITE)
			file.store_buffer(PackedByteArray([9,9,9,1]) if broken=="garbage" else PackedByteArray([1]).duplicate()+"x".repeat(20000).to_utf8_buffer())
			file.close()
		assert(store.read().is_empty() and not FileAccess.file_exists(PATH), broken)
		vault.lost = false
	store.accepted("a","b")
	vault.refuse = true
	store.accepted("c","d")
	assert(not FileAccess.file_exists(PATH))
	vault.refuse = false
	vault.enabled = false
	store.accepted("a","b")
	assert(not FileAccess.file_exists(PATH))

	# The real service object polls the driver and hands the login over once.
	var services := Services.new()
	root.add_child(services)
	services.accounts.vault = vault
	services.accounts.path = PATH
	services.accounts.wanted = true
	vault.enabled = true
	services.gateway.link.driver.accepted_login = ["e","f"]
	services.session()
	assert(store.read()=={"user":"e","password":"f"} and services.gateway.link.driver.take_login().is_empty())
	assert(services.session().saved==[{"user":"e","ready":true}])
	# Dịch vụ chỉ có một máy chủ: không có bước chọn máy chủ, vẫn phải nhớ nhân vật (KiemTheMobile#433).
	services.signed_in = "e"
	var link = services.gateway.link
	assert(link.driver.directory.groups.is_empty())
	link.phase = "roster"
	link.driver.roster = [{"id":7,"name":"Kiếm Khách","level":35,"faction":2,"sex":1}]
	services.perform("select",{"index":0})
	assert(services.accounts.rows()[0].name=="Kiếm Khách" and services.accounts.rows()[0].level==35 and not services.accounts.rows()[0].has("server"))
	# Tạo nhân vật: bị từ chối thì không ghi, vào được thì ghi.
	for step in [["creation","Kiếm Khách"],["loading_region","Tân Thủ"]]:
		link.phase = step[0]
		services.note_play("create",{"nickname":"Tân Thủ","sex":0,"village":1})
		assert(services.accounts.rows()[0].name==step[1])
	link.phase = "guest"
	assert(services.session().saved[0].name=="Tân Thủ")
	services.accounts.erase()
	services.accounts.wanted = true
	services.accounts.accepted("e","f")
	# Không mở được mật khẩu thì báo lỗi ngay, không đứng chờ; xóa thì mất hẳn.
	await services.perform("login_saved",{"user":"lạ"})
	assert(services.session().phase=="guest" and services.session().failure!="")
	await services.perform("forget_account",{"user":"e"})
	assert(services.session().saved.is_empty() and store.read().is_empty())
	vault.enabled = false
	assert(not services.accounts.supported())
	services.free()
	driver.free()
	scene.free()
	print("PASS remember account")
	quit()
