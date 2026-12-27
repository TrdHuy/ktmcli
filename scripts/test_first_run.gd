extends SceneTree
# Lần mở đầu (KiemTheMobile#315): máy trắng tải đủ bộ hình ngay trong màn tải, mạng đứng thì vào game bằng giao diện cũ, thiếu một gói
# thì chỉ mất gói đó, máy đủ gói thì không tải lại. Máy chủ ở đây là TCP thật, nói HTTP vừa đủ dùng.
const Pack = preload("res://src/infra/content/interface_kit.gd")
const Updater = preload("res://src/infra/content/updater.gd")
const PATIENCE := 600
var base := OS.get_temp_dir()+"/ktm-first-run-%d"%OS.get_process_id()
var failures := 0
var server := Server.new()
var catalog := {"schema":1,"version":"v1","min_app":1,"max_app":1,"packs":{}}
var kit := {"schema":1,"packs":{}}

class Server extends Node:
	var tcp := TCPServer.new()
	var files := {}
	var asked := []
	var stalled := ""                                            # file gửi nửa chừng rồi đứng
	var dripped := ""                                            # file nhỏ giọt, lâu hơn hạn chờ nhưng không đứng
	var open := []

	func _process(_delta:float):
		while tcp.is_connection_available():
			open.append({"peer":tcp.take_connection(),"text":"","body":null,"sent":0,"next":0})
		for link in open.duplicate():
			link.peer.poll()
			if link.peer.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
				open.erase(link)
			elif link.body==null:
				link.text += link.peer.get_utf8_string(link.peer.get_available_bytes()) if link.peer.get_available_bytes()>0 else ""
				if link.text.contains("\r\n\r\n"):
					link.name = link.text.get_slice(" ",1).trim_prefix("/")
					asked.append(link.name)
					link.body = files.get(link.name,PackedByteArray())
					link.peer.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n"%["200 OK" if files.has(link.name) else "404 No",link.body.size()]).to_utf8_buffer())
			else:
				send(link)

	func send(link:Dictionary):
		var limit:int = link.body.size()
		if link.name==stalled:
			limit /= 2
		elif link.name==dripped:
			if Time.get_ticks_msec()<link.next:
				return
			link.next = Time.get_ticks_msec()+PATIENCE/4
			limit = mini(limit,link.sent+limit/8+1)
		if link.sent<limit:
			link.peer.put_data(link.body.slice(link.sent,limit))
			link.sent = limit
		elif link.sent==link.body.size():
			link.peer.disconnect_from_host()
			open.erase(link)

class Shelf extends "res://src/infra/content/cache_store.gd":
	var folder:String

	func previous():
		return null

	func path(item:Dictionary) -> String:
		return folder+"/"+item.sha256+".zip"

# Chỉ bỏ bước dựng bảng cấu hình, mọi phần tải và kiểm là thật.
class Machine extends Updater:
	var groups := []
	var shown := {}
	var planned := 0

	func _process(_delta:float):
		if status.phase.begins_with("loading"):
			var now:Dictionary = download_status().progress
			shown[now.file] = true
			planned = now.files

	func install(_doc:Dictionary,_commit:bool,_measure=null) -> bool:
		fetch_kit(kit)
		groups = (await take_kit(kit,0 if kit.get("stalled",false) else kit_patience_ms)).keys()
		status = {"phase":"ready","version":"v1","reason":""}
		return true

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func pack(name:String) -> Dictionary:
	var file := base+"/"+name+".nguon"
	var zip := ZIPPacker.new()
	zip.open(file)
	zip.start_file("ui.json")
	zip.write_file(JSON.stringify({"schema":Pack.SCHEMA,"mon":{}}).to_utf8_buffer())
	zip.close_file()
	zip.start_file("nhieu.bin")
	zip.write_file(Crypto.new().generate_random_bytes(20000))
	zip.close_file()
	zip.close()
	var bytes := FileAccess.get_file_as_bytes(file)
	var digest := FileAccess.get_sha256(file)
	var url := name+".zip" if name in ["world","actors"] else "regions/"+digest+".zip"
	server.files[url] = bytes
	return {"url":url,"size":bytes.size(),"sha256":digest}

func machine(folder:String) -> Machine:
	DirAccess.make_dir_recursive_absolute(base+"/"+folder)
	var result := Machine.new()
	result.store = Shelf.new()
	result.store.folder = base+"/"+folder
	result.kit_patience_ms = PATIENCE
	root.add_child(result)
	server.asked.clear()
	return result

# Mở app một lần, trả số mili giây tới lúc xong.
func boot(target:Machine) -> int:
	var began := Time.get_ticks_msec()
	await target.start({"origin":"http://127.0.0.1:%d/"%server.tcp.get_local_port(),"app_version":1})
	check(target.status.phase=="ready","không vào được game: %s"%[target.status])
	return Time.get_ticks_msec()-began

func run():
	DirAccess.make_dir_recursive_absolute(base)
	root.add_child(server)
	server.tcp.listen(0,"127.0.0.1")
	for name in ["world","actors"]:
		catalog.packs[name] = pack(name).merged({"group":"required"})
	kit.font = pack("font")
	for name in Pack.GROUPS+Pack.EXTRAS:
		kit.packs[name] = pack(name)
	server.files["catalog.json"] = JSON.stringify(catalog).to_utf8_buffer()
	server.files["regions/ui.json"] = JSON.stringify(kit).to_utf8_buffer()
	var full:Array = ["font"]+Pack.GROUPS+Pack.EXTRAS
	await check_full(full)
	await check_damage(full)
	await check_stall(full)
	await check_missing(full)
	await check_no_index()
	if failures==0:
		print("PASS first run: máy trắng, mạng chậm, mạng đứng, thiếu gói, đủ gói, gói hỏng, nguồn không có bộ hình")
	quit(1 if failures else 0)

func check_full(full:Array):
	var fresh := machine("trang")
	server.dripped = kit.packs.hud.url
	var spent := await boot(fresh)
	server.dripped = ""
	check(spent>PATIENCE,"gói nhỏ giọt phải lâu hơn hạn chờ thì mới thử được")
	check(fresh.groups.size()==full.size(),"máy trắng, mạng chậm mà không đứng: phải đủ hình ngay lần đầu, có %s"%[fresh.groups])
	check(fresh.planned==2+full.size() and fresh.shown.has("hud.zip"),"thanh tải phải đếm cả gói hình: %d %s"%[fresh.planned,fresh.shown.keys()])
	check(fresh.meter.complete==fresh.planned and fresh.meter.done==fresh.meter.total,"tiến độ phải tới hết")
	fresh.queue_free()
	var again := machine("trang")
	await boot(again)
	check(server.asked.size()==2 and again.planned==0 and again.groups.size()==full.size(),"máy đủ gói không tải lại: %s"%[server.asked])
	again.queue_free()

# Gói trong máy bị hỏng mà vẫn đúng cỡ: phải phát hiện, tải lại đúng gói đó rồi dùng.
func check_damage(full:Array):
	var target := machine("trang")
	var spoiled:String = target.store.path(kit.packs.chung)
	var bytes := FileAccess.get_file_as_bytes(spoiled)
	bytes[bytes.size()/2] ^= 0xff
	FileAccess.open(spoiled,FileAccess.WRITE).store_buffer(bytes)
	await boot(target)
	check(target.groups.size()==full.size() and server.asked.size()==3 and server.asked.any(func(url): return kit.packs.chung.url in url),"gói hỏng phải tải lại: %s"%[server.asked])
	target.queue_free()

func check_stall(full:Array):
	# Đứng ở gói bắt buộc phải có: vào game bằng giao diện cũ.
	var target := machine("dung")
	server.stalled = kit.packs.chung.url
	var spent := await boot(target)
	check(target.groups.is_empty() and spent>=PATIENCE and spent<PATIENCE*3,"mạng đứng thì bỏ chờ đúng hạn: %d ms, %s"%[spent,target.groups])
	# Mạng có lại thì phần thiếu tải tiếp ở nền, lần mở sau đủ.
	server.stalled = ""
	target.queue_free()
	target = machine("dung")
	await boot(target)
	check(target.groups.size()==full.size(),"lần mở sau phải đủ hình")
	target.queue_free()
	# Đứng ở một nhóm thêm khi các nhóm khác đã có: chỉ thiếu nhóm đó.
	target = machine("dung")
	DirAccess.remove_absolute(target.store.path(kit.packs[Pack.EXTRAS[0]]))
	server.stalled = kit.packs[Pack.EXTRAS[0]].url
	await boot(target)
	server.stalled = ""
	check(target.groups.size()==full.size()-1 and not target.groups.has(Pack.EXTRAS[0]),"nhóm đang đứng không được kéo theo nhóm khác: %s"%[target.groups])
	target.queue_free()

func check_missing(full:Array):
	var target := machine("thieu")
	var bytes:PackedByteArray = server.files[kit.packs.hud.url]
	server.files.erase(kit.packs.hud.url)
	var spent := await boot(target)
	server.files[kit.packs.hud.url] = bytes
	check(target.groups.size()==full.size()-1 and not target.groups.has("hud") and spent<PATIENCE*2,"nguồn thiếu một gói: %d ms, %s"%[spent,target.groups])
	target.queue_free()

func check_no_index():
	var target := machine("cu")
	server.files.erase("regions/ui.json")
	await boot(target)
	check(target.groups.is_empty() and target.planned==2,"nguồn không có bộ hình thì chạy như cũ")
	target.queue_free()
