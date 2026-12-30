extends SceneTree
# Màn chờ bản đồ tăng theo số byte đã nhận (KiemTheMobile#372): lần vào đầu và lúc đổi bản đồ, nguồn có Content-Length và nguồn gửi chunked.
# Bản web luôn như nguồn chunked: HTTPClient không cho biết cỡ. Máy chủ là TCP thật, gửi nhỏ giọt.
const Updater = preload("res://src/infra/content/updater.gd")
const Services = preload("res://src/infra/services.gd")
const Cover = preload("res://src/ui/loading.gd")
const SLICES := 16
const PAUSE := 60
const MAPS := [3,4]
var base := OS.get_temp_dir()+"/ktm-loading-%d"%OS.get_process_id()
var failures := 0
var server := Server.new()
var written := []

class Server extends Node:
	var tcp := TCPServer.new()
	var files := {}
	var sized := true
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
					link.body = files[link.text.get_slice(" ",1).trim_prefix("/")]
					var length := "Content-Length: %d\r\n"%link.body.size() if sized else "Transfer-Encoding: chunked\r\n"
					link.peer.put_data(("HTTP/1.1 200 OK\r\n"+length+"Connection: close\r\n\r\n").to_utf8_buffer())
			elif link.sent==link.body.size():
				link.peer.disconnect_from_host()
				open.erase(link)
			elif Time.get_ticks_msec()>=link.next:
				link.next = Time.get_ticks_msec()+PAUSE
				var to := mini(link.body.size(),link.sent+ceili(link.body.size()/float(SLICES)))
				if not sized:
					link.peer.put_data(("%x\r\n"%(to-link.sent)).to_utf8_buffer())
				link.peer.put_data(link.body.slice(link.sent,to))
				if not sized:
					link.peer.put_data(("\r\n"+("0\r\n\r\n" if to==link.body.size() else "")).to_utf8_buffer())
				link.sent = to

class Shelf extends "res://src/infra/content/cache_store.gd":
	var folder:String

	func path(item:Dictionary) -> String:
		return folder+"/"+item.sha256+".zip"

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("SCRIPT ERROR "+text)

func pack(contents:Dictionary) -> Dictionary:
	var file := base+"/nguon.zip"
	var zip := ZIPPacker.new()
	zip.open(file)
	for name in contents:
		zip.start_file(name)
		zip.write_file(contents[name])
		zip.close_file()
	zip.close()
	var digest := FileAccess.get_sha256(file)
	var url := "regions/"+digest+".zip"
	server.files[url] = FileAccess.get_file_as_bytes(file)
	written.append(digest+".zip")
	return {"url":url,"size":server.files[url].size(),"sha256":digest}

func noise(count:int) -> PackedByteArray:
	return Crypto.new().generate_random_bytes(count)

func song() -> PackedByteArray:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	clip.data = noise(640000)
	clip.save_to_wav(base+"/nhac.wav")
	return FileAccess.get_file_as_bytes(base+"/nhac.wav")

func prepare():
	var points := JSON.stringify({"npc":[],"monster":[],"gather":[],"portal":[]}).to_utf8_buffer()
	var music := {}
	for id in MAPS:
		var grid := pack({"land.bin":noise(128*128),"zones.bin":noise(128*128),"points.json":points})
		server.files["regions/%d.json"%id] = JSON.stringify({"map":id,"side":128,"bounds":[1,1,3,4],"grid":grid,
			"images":pack({"t1.webp":noise(400000)})}).to_utf8_buffer()
		music[str(id)] = pack({"music.wav":song()})
	server.files["regions/music.json"] = JSON.stringify(music).to_utf8_buffer()

func run():
	DirAccess.make_dir_recursive_absolute(base)
	root.add_child(server)
	server.tcp.listen(0,"127.0.0.1")
	prepare()
	var services := Services.new()
	root.add_child(services)
	var cover := Cover.new()
	root.add_child(cover)
	for sized in [true,false]:
		server.sized = sized
		var folder := base+"/"+str(sized)
		DirAccess.make_dir_recursive_absolute(folder)
		var updater := Updater.new()
		updater.store = Shelf.new()
		updater.store.folder = folder
		updater.active = {"version":1}
		updater.settings = {"origin":"http://127.0.0.1:%d/"%server.tcp.get_local_port()}
		root.add_child(updater)
		# Bản đồ thứ hai là lúc đổi bản đồ: cùng một updater, mọi gói đều mới.
		for id in MAPS:
			await enter(updater,services,cover,id,"%s, map %d"%["có Content-Length" if sized else "chunked",id])
		# Vào lại bản đồ vừa rồi: gói đã có trong máy, không có lượt tải nào để báo.
		var again := {"name":"A","done":0,"total":0,"actors":false}
		check(not (await updater.load_region(MAPS[1],{"HorizontalCount":1,"VerticalCount":1},again)).is_empty() and again.track!=null,"vào lại bằng gói trong máy")
		updater.free()
		for name in written:
			DirAccess.remove_absolute(folder+"/"+name)
		DirAccess.remove_absolute(folder)
	services.loading = {}
	services.free()
	for name in ["nguon.zip","nhac.wav"]:
		DirAccess.remove_absolute(base+"/"+name)
	DirAccess.remove_absolute(base)
	if failures==0:
		print("PASS màn chờ bản đồ tăng theo byte của gói hình và gói nhạc, có Content-Length hay chunked, lần đầu và đổi bản đồ")
	quit(1 if failures else 0)

func enter(updater:Updater,services:Services,cover:Cover,id:int,label:String):
	var progress := {"name":"A","done":0,"total":0,"actors":false}
	services.loading = progress
	var seen := {"catalog":[],"packs":[],"music":[]}
	var finished := []
	load_map(updater,id,progress,finished)
	while finished.is_empty():
		cover.report(services.loading_status())
		var part:String = progress.get("stage","packs" if progress.total>0 else "catalog")
		if seen.has(part) and (seen[part].is_empty() or seen[part][-1]!=cover.value):
			seen[part].append(cover.value)
		await process_frame
	check(finished[0],label+": không vào được bản đồ")
	check(seen.catalog==[0],label+": chưa biết phải tải bao nhiêu thì đứng ở 0, có %s"%[seen.catalog])
	check(rising(seen.packs) and seen.packs.filter(func(value): return value>0 and value<100).size()>=6,label+": gói hình phải tăng dần, có %s"%[seen.packs])
	check(rising(seen.music) and seen.music.size()>=5 and seen.music[0]==10 and seen.music[-1]<=20,label+": gói nhạc phải tăng dần từ 10 tới 20, có %s"%[seen.music])

func load_map(updater:Updater,id:int,progress:Dictionary,finished:Array):
	finished.append(not (await updater.load_region(id,{"HorizontalCount":1,"VerticalCount":1},progress)).is_empty())

func rising(values:Array) -> bool:
	return range(1,values.size()).all(func(i): return values[i]>=values[i-1])
