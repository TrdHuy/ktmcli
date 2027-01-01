extends SceneTree

# Tiến độ và kịch bản hướng dẫn ở infra (KiemTheMobile#437): ghi theo máy chủ và nhân vật, đọc lại sau khi mở app, file hỏng không làm hỏng game.
const Store = preload("res://src/infra/guide_progress.gd")
const Content = preload("res://src/infra/content.gd")
const Module = preload("res://src/infra/module.gd")
const Services = preload("res://src/infra/services.gd")
const Infra = preload("res://src/infra/infra.gd")
const PATH := "user://guide-progress-test.json"
const SAVED := {"skipped":false,"seen":{"chao":1}}

class Entry:
	var body:PackedByteArray
	func bytes(_name:String) -> PackedByteArray: return body

# Như localStorage: chỉ có chuỗi, chưa có thì trả null.
class Vault:
	var kept := {}
	func setItem(name:String,text:String): kept[name] = text
	func getItem(name:String): return kept.get(name)

func _init():
	call_deferred("start")

func store(server:=1,origin:="http://a/") -> Store:
	var result := Store.new()
	result.path = PATH
	result.enter(origin,server)
	return result

func write(text:String):
	var file := FileAccess.open(PATH,FileAccess.WRITE)
	file.store_string(text)
	file.close()

func start():
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	assert(store().read(7).is_empty())
	store().save(7,SAVED)
	assert(store().read(7)==SAVED,"mở lại app vẫn còn")
	assert(store().read(8).is_empty() and store(2).read(7).is_empty() and store(1,"http://b/").read(7).is_empty())
	assert(not FileAccess.file_exists(PATH+".part"))
	var many := store()
	for role in range(100,100+Store.KEPT):
		many.save(role,SAVED)
	var kept := store()
	assert(many.read(7).is_empty() and many.read(100)==SAVED and kept.read(100)==SAVED and kept.rows.size()==Store.KEPT)
	for broken in ["","[]","{","{\"http://a/|1:7\":{\"skipped\":1}}"]:
		write(broken)
		assert(store().read(7).is_empty())
	store().save(7,SAVED)
	assert(store().read(7)==SAVED,"file hỏng thì ghi đè được")

	# Bản web: ghi thẳng vào trình duyệt, không đụng file.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var vault := Vault.new()
	var web := store()
	web.vault = vault
	assert(web.read(7).is_empty())
	web.save(7,{"skipped":true,"seen":{"chao":2}})
	var again := store()
	again.vault = vault
	assert(again.read(7)=={"skipped":true,"seen":{"chao":2}} and not FileAccess.file_exists(PATH))
	vault.kept[PATH] = "{"
	again = store()
	again.vault = vault
	assert(again.read(7).is_empty())

	# Kịch bản trong gói hình.
	assert(Content.guides({}).is_empty())
	var entry := Entry.new()
	for body in ["{\"schema\":\"x\"}","[1]","{"]:
		entry.body = body.to_utf8_buffer()
		assert(Content.guides({"huong-dan":{"tutorial.json":{"pack":entry,"file":true}}}).size()==(1 if body.length()>4 else 0))

	# Lệnh lưu đi qua cửa của infra và quay lại ở Frame.
	var services := Services.new()
	services.guides = store()
	var infra := Infra.new(services)
	root.add_child(infra)
	var link:Module.Connection = infra.connection()
	assert(link.poll().hero.guide_progress==null,"chưa vào game thì null")
	services.gateway.link.phase = "playing"
	services.gateway.link.driver.active = true
	services.gateway.link.driver.role_id = 9
	assert(link.poll().hero.guide_progress=={},"nhân vật mới trên máy này")
	var command := Module.Command.new()
	command.op = "save_guide"
	command.data = {"skipped":true,"seen":{}}
	link.send(command)
	assert(link.poll().hero.guide_progress==command.data and store().read(9)==command.data)
	infra.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("PASS tiến độ hướng dẫn nhớ theo máy chủ và nhân vật")
	quit()
