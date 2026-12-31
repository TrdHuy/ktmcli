extends SceneTree
# Gói nhân vật nén ASTC 4x4 (KiemTheMobile#361): chọn loại hình, đọc gói, và luôn còn hình PNG khi gói ASTC hỏng.
# Máy chủ nằm trong bộ nhớ, còn kiểm SHA-256, cache trên máy và đọc gói là code thật.

const Updater = preload("res://src/infra/content/updater.gd")
const Loader = preload("res://src/infra/content/asset_loader.gd")
const ASTC = Image.FORMAT_ASTC_4x4
const PNG = Image.FORMAT_RGBA8

# Máy không màn hình không có GPU, nên bài thử tự trả lời thay GPU ở những ca cần máy đọc được ASTC.
class Capable extends "res://src/infra/content/asset_loader.gd":
	func keeps_astc() -> bool:
		return true

# Bộ đếm của GPU do bài thử quyết định: noise là số byte hình khác chen vào từng lần đo, hết danh sách thì lặp lại số cuối.
class Counted extends "res://src/infra/content/asset_loader.gd":
	var pixel := 1
	var noise := [0]
	var reads := 0

	func astc_bytes(width:int,height:int) -> int:
		reads += 1
		return width*height*pixel+noise[mini(reads,noise.size())-1]

class Source extends "res://src/infra/content/updater.gd":
	var server := {}
	var asked := []

	func fetch(url:String,_limit:int,destination:="",progress:Dictionary={}) -> Array:
		var name := url.trim_prefix("memory/regions/")
		asked.append(name)
		progress.response_code = 200 if server.has(name) else 404
		if not server.has(name):
			return []
		if destination:
			var file := FileAccess.open(destination,FileAccess.WRITE)
			file.store_buffer(server[name])
			return [PackedByteArray()]
		return [server[name]]

var written := {}
var serial := 0

func _initialize():
	verify.call_deferred()

func zip(entries:Dictionary) -> PackedByteArray:
	var path := "user://texture-profile.zip"
	var archive := ZIPPacker.new()
	assert(archive.open(path)==OK)
	for name in entries:
		archive.start_file(name)
		archive.write_file(entries[name])
		archive.close_file()
	archive.close()
	return FileAccess.get_file_as_bytes(path)

func parts(rect:=[0,0,4,4]) -> PackedByteArray:
	return JSON.stringify([[0,5]+rect+[-2,-3]]).to_utf8_buffer()

func info(changes:={}) -> PackedByteArray:
	return JSON.stringify({"version":1,"profile":"astc4x4","width":8,"height":12,"mipmaps":1,"pixels":"0".repeat(64)}.merged(changes,true)).to_utf8_buffer()

func clip(changes:={},size:=96) -> PackedByteArray:
	var data := PackedByteArray([0x13,0xAB,0xA1,0x5C,4,4,1,8,0,0,12,0,0,1,0,0])
	for at in changes:
		data[at] = changes[at]
	data.resize(16+size)
	return data

func picture(suffix:String) -> PackedByteArray:
	var image := Image.create(8,12,false,Image.FORMAT_RGBA8)
	return image.save_webp_to_buffer() if suffix=="webp" else image.save_png_to_buffer()

func astc_pack(changes:={}) -> PackedByteArray:
	var entries := {"clip.astc":clip(),"parts.json":parts(),"texture.json":info()}
	for name in changes:
		if changes[name]==null:
			entries.erase(name)
		else:
			entries[name] = changes[name]
	return zip(entries)

func png_pack(suffix:="png",tight:=true) -> PackedByteArray:
	var entries := {"clip."+suffix:picture(suffix),"parts.json":parts()}
	if tight:
		entries["texture.json"] = info({"profile":"png"})
	return zip(entries)

# Đặt gói lên máy chủ. Mỗi gói có một mã riêng để đếm được gói nào đã tải.
func item(server:Dictionary,bytes:PackedByteArray) -> Dictionary:
	serial += 1
	bytes = bytes+("%08d"%serial).to_utf8_buffer()
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_SHA256)
	sum.update(bytes)
	var sha := sum.finish().hex_encode()
	server[sha+".zip"] = bytes
	written[sha] = true
	return {"sha256":sha,"size":bytes.size(),"url":"regions/"+sha+".zip"}

func publish(server:Dictionary,name:String,table:Dictionary):
	server[name+".json"] = JSON.stringify(table).to_utf8_buffer()

const FOLDERS := ["Male/Armor/a","Male/Armor/b","Male/Helm/h"]

# Hai động tác, hai hướng, hai áo và một mũ, đủ cả hai loại hình.
func world(textures={"astc4x4":1}) -> Dictionary:
	var server := {}
	var table := {"actions":{"":{"normal":{"Stand":"Stand","Run":"Run"}}},"order":{"Male":{"DEFAULT":{}}}}
	if textures!=null:
		table.textures = textures
	publish(server,"layers",table)
	for action in ["Stand","Run"]:
		for kind in ["",".astc4x4"]:
			var index := {}
			for folder in FOLDERS:
				index[folder] = {}
				for direction in 2:
					index[folder][str(direction)] = item(server,astc_pack() if kind else png_pack())
			publish(server,"layers-"+action+kind,index)
	return server

func table(server:Dictionary,name:String) -> Dictionary:
	return JSON.parse_string(server[name+".json"].get_string_from_utf8())

func client(server:Dictionary,capable:=true) -> Source:
	var source := Source.new()
	source.server = server
	source.settings = {"origin":"memory/"}
	if capable:
		source.loader = Capable.new()
	root.add_child(source)
	return source

func wear(source:Source,action:="Stand",direction:=0,armor:="a",head:="h") -> Dictionary:
	source.asked.clear()
	return await source.layers({"action":action,"sex":"Male","direction":direction,
		"skin":{"Armor":armor,"Head":head,"Weapon":"","Rider":"","Mantle":""}})

func formats(look:Dictionary) -> Array:
	return look.parts.values().map(func(part): return part.image.get_format()) if look else []

func names(server:Dictionary,index:String,folders:Array,direction:="0") -> Array:
	return folders.map(func(folder): return table(server,index)[folder][direction].sha256+".zip")

func check_choice():
	# Có ASTC thì chỉ tải ASTC: không chỉ mục PNG, không gói PNG.
	var server := world()
	var source := client(server)
	var look := await wear(source)
	assert(formats(look)==[ASTC,ASTC])
	var body:Array = ["Male/Armor/a","Male/Helm/h"]
	assert(source.asked==["layers.json","layers-Stand.astc4x4.json"]+names(server,"layers-Stand.astc4x4",body),str(source.asked))
	assert(look.parts.Armor.frames=={0:{5:[0.0,0.0,4.0,4.0,-2.0,-3.0]}} and look.parts.Armor.image.get_size()==Vector2(8,12))
	# Đang chơi mà danh mục đổi thì vẫn giữ loại đã chọn. Mở lại game mới theo công tắc mới.
	publish(server,"layers",table(server,"layers").merged({"textures":{}},true))
	source.retire_index()
	assert(formats(await wear(source,"Run"))==[ASTC,ASTC])
	source.free()
	source = client(server)
	assert(formats(await wear(source))==[PNG,PNG])
	assert(source.asked==["layers.json","layers-Stand.json"]+names(server,"layers-Stand",body),str(source.asked))
	source.free()
	# Danh mục không có công tắc, hoặc ghi version lạ.
	for textures in [null,{},[],{"astc4x4":2},{"astc4x4":"1"},{"astc4x4":1.5},{"etc2":1}]:
		source = client(world(textures))
		assert(formats(await wear(source))==[PNG,PNG],str(textures))
		assert(not source.asked.any(func(name): return "astc4x4" in name))
		source.free()
	# GPU không giữ được ASTC. Máy không màn hình rơi đúng vào ca này nên dùng code dò thật.
	source = client(world(),false)
	assert(not source.loader.keeps_astc() and formats(await wear(source))==[PNG,PNG])
	assert(not source.asked.any(func(name): return "astc4x4" in name))
	source.free()

func check_probe():
	var tries := Loader.ASTC_TRIES
	var small:int = Loader.ASTC_PROBES[0][0]*Loader.ASTC_PROBES[0][1]
	var large:int = Loader.ASTC_PROBES[1][0]*Loader.ASTC_PROBES[1][1]
	assert(small!=large)
	# [byte mỗi điểm ảnh, số byte chen vào, kết quả]. Luồng khác tạo hay bỏ hình chỉ làm phải đo lại.
	for case in [[1,[0],true],[1,[4096,0],true],[1,[-4096,0],true],[1,[0,64,0],true],[1,range(1,tries)+[0],true],
			# Lúc nào cũng nhiễu thì chịu, dùng PNG.
			[1,[4096],false],
			# GPU giải nén ra RGBA: bỏ đúng số byte thừa của một cỡ vẫn không khớp cỡ kia.
			[4,[0],false],[4,[4096,0],false],[4,[-3*small],false],[4,[-3*large],false],[4,[-3*small,0],false],[4,[0,-3*large],false],
			# Không có GPU thì không byte nào.
			[0,[0],false]]:
		var loader := Counted.new()
		loader.pixel = case[0]
		loader.noise = case[1]
		assert(loader.keeps_astc()==case[2],str(case))
		assert(loader.reads<=2*tries)
	# Máy yên thì đo một lần là xong.
	for pixel in [1,4]:
		var quiet := Counted.new()
		quiet.pixel = pixel
		assert(quiet.keeps_astc()==(pixel==1) and quiet.reads==2)

func check_cache():
	var server := world()
	var source := client(server)
	var first := await wear(source)
	# Đổi hướng, động tác, áo: chỉ tải đúng gói mới cần.
	var stand := "layers-Stand.astc4x4"
	var body:Array = ["Male/Armor/a","Male/Helm/h"]
	assert(formats(await wear(source,"Stand",1))==[ASTC,ASTC] and source.asked==names(server,stand,body,"1"))
	assert(formats(await wear(source,"Stand",0,"b"))==[ASTC,ASTC] and source.asked==names(server,stand,["Male/Armor/b"]))
	assert(formats(await wear(source,"Run"))==[ASTC,ASTC])
	assert(source.asked==["layers-Run.astc4x4.json"]+names(server,"layers-Run.astc4x4",body))
	# Quay lại dáng cũ: cùng một texture trong RAM. Vượt 48 gói thì bỏ gói cũ nhất.
	var again := await wear(source)
	assert(not source.asked and is_same(again.parts.Armor,first.parts.Armor))
	var loaded:Dictionary = source.actors.components
	while loaded.size()<48:
		loaded["x%d"%loaded.size()] = {}
	var oldest:String = loaded.keys()[0]
	assert(formats(await wear(source,"Run",1))==[ASTC,ASTC] and loaded.size()==48 and not loaded.has(oldest))
	# Sang màn khác: đọc lại chỉ mục, gói lấy từ máy.
	source.retire_index()
	assert(formats(await wear(source))==[ASTC,ASTC] and source.asked==["layers.json",stand+".json"])
	source.free()
	# Mở lại game: vẫn từ máy. File trên máy bị hỏng thì tải lại.
	source = client(server)
	assert(formats(await wear(source))==[ASTC,ASTC] and source.asked==["layers.json",stand+".json"])
	var pack:Dictionary = table(server,stand)["Male/Armor/a"]["0"]
	var file := FileAccess.open(source.store.path(pack),FileAccess.READ_WRITE)
	file.seek(40)
	file.store_8(file.get_8()^1)
	file.close()
	source.retire_index()
	assert(formats(await wear(source))==[ASTC,ASTC] and source.asked.has(pack.sha256+".zip"))
	source.free()

func check_fallback():
	var broken := {
		"không có texture.json":{"texture.json":null},
		"texture.json hỏng":{"texture.json":"{".to_utf8_buffer()},
		"texture.json là mảng":{"texture.json":"[1]".to_utf8_buffer()},
		"thiếu số version":{"texture.json":info({"version":null})},
		"version lạ":{"texture.json":info({"version":2})},
		"sai profile":{"texture.json":info({"profile":"etc2"})},
		"có mip":{"texture.json":info({"mipmaps":2})},
		"kích thước khác header":{"texture.json":info({"width":12,"height":8})},
		"kích thước là chữ":{"texture.json":info({"width":"8"})},
		"không chia hết cho 4":{"texture.json":info({"width":6}),"clip.astc":clip({7:6})},
		"quá 2048":{"texture.json":info({"width":2052}),"clip.astc":clip({7:4,8:8},2052*12)},
		"sai số nhận dạng":{"clip.astc":clip({0:0})},
		"header 4 byte của #360":{"clip.astc":PackedByteArray([8,0,12,0])+clip().slice(16)},
		"block 8x8":{"clip.astc":clip({4:8,5:8})},
		"hai lớp":{"clip.astc":clip({13:2})},
		"cắt cụt":{"clip.astc":clip({},80)},
		"thừa byte":{"clip.astc":clip({},112)},
		"file rỗng":{"clip.astc":PackedByteArray()},
		"không có clip.astc":{"clip.astc":null},
		"không có parts.json":{"parts.json":null},
		"parts.json hỏng":{"parts.json":"[[0,5]]".to_utf8_buffer()},
		"rect ngoài hình":{"parts.json":parts([6,0,4,4])}}
	for reason in broken:
		var server := world()
		var index := table(server,"layers-Stand.astc4x4")
		index["Male/Armor/a"]["0"] = item(server,astc_pack(broken[reason]))
		publish(server,"layers-Stand.astc4x4",index)
		await expect_png(server,index["Male/Armor/a"]["0"],reason)
	# Gói tải về không đúng SHA-256, bị cắt, hoặc không có trên máy chủ.
	for mode in ["sai hash","tải thiếu","404"]:
		var server := world()
		var bad:Dictionary = table(server,"layers-Stand.astc4x4")["Male/Armor/a"]["0"]
		var bytes:PackedByteArray = server[bad.sha256+".zip"]
		if mode=="404":
			server.erase(bad.sha256+".zip")
		else:
			bytes[bytes.size()-1] ^= 1
			server[bad.sha256+".zip"] = bytes if mode=="sai hash" else bytes.slice(0,50)
		await expect_png(server,bad,mode)

# Áo dùng PNG, mũ vẫn ASTC, và gói hỏng không bị thử lại trong cùng màn.
func expect_png(server:Dictionary,bad:Dictionary,reason:String):
	var source := client(server)
	var look := await wear(source)
	assert(formats(look)==[PNG,ASTC],reason+str(formats(look)))
	assert(source.asked.has("layers-Stand.json") and source.asked.has(names(server,"layers-Stand",["Male/Armor/a"])[0]),reason)
	assert(not source.asked.has(names(server,"layers-Stand",["Male/Helm/h"])[0]),reason)
	source.actors.components.clear()
	assert(formats(await wear(source))==[PNG,ASTC] and not source.asked.has(bad.sha256+".zip"),reason)
	source.free()

func check_index():
	# Không có chỉ mục ASTC: dùng PNG, mỗi màn chỉ hỏi một lần.
	var server := world()
	server.erase("layers-Stand.astc4x4.json")
	var source := client(server)
	assert(formats(await wear(source))==[PNG,PNG] and source.asked.count("layers-Stand.astc4x4.json")==1)
	assert(formats(await wear(source,"Stand",1))==[PNG,PNG] and not source.asked.has("layers-Stand.astc4x4.json"))
	assert(formats(await wear(source,"Run"))==[ASTC,ASTC])
	source.free()
	# Chỉ mục thiếu một bộ, một hướng, hoặc ghi mục hỏng: chỉ gói đó dùng PNG.
	for mode in ["bộ","hướng","mục"]:
		server = world()
		var index := table(server,"layers-Stand.astc4x4")
		if mode=="bộ":
			index.erase("Male/Armor/a")
		elif mode=="hướng":
			index["Male/Armor/a"]["0"] = null
		else:
			index["Male/Armor/a"]["0"].url = "http://other/x.zip"
		publish(server,"layers-Stand.astc4x4",index)
		source = client(server)
		assert(formats(await wear(source))==[PNG,ASTC],mode)
		# Mũ không có ở cả hai danh mục thì bỏ qua như trước. Không đọc được danh mục PNG thì chưa biết, nên phải báo lỗi để thử lại.
		var look := await wear(source,"Stand",0,"b","none")
		assert(look.parts.keys()==["Armor"])
		source.retire_index()
		server.erase("layers-Stand.json")
		assert((await wear(source,"Stand",0,"b","none")).is_empty())
		source.free()
	# Cả hai loại đều hỏng: báo lỗi như gói PNG hỏng trước đây.
	server = world()
	for name in ["layers-Stand.astc4x4","layers-Stand"]:
		server.erase(names(server,name,["Male/Armor/a"])[0])
	source = client(server)
	assert((await wear(source)).is_empty())
	source.free()

# Hình trên đầu của chiêu (KiemTheMobile#445): một khung 8x12 đậm tới hàng 8, dưới đó là quầng sáng nhạt.
func aura_world(packed:bool) -> Dictionary:
	var image := Image.create_empty(8,12,false,PNG)
	image.fill(Color(1,1,1,0.1))
	image.fill_rect(Rect2i(0,0,8,8),Color.WHITE)
	var entries := {"poses.json":JSON.stringify([[0,0,8,12,-4,-160]]).to_utf8_buffer()}
	if packed:
		image.compress(Image.COMPRESS_ASTC,Image.COMPRESS_SOURCE_GENERIC,Image.ASTC_FORMAT_4x4)
		entries.merge({"clip.astc":clip().slice(0,16)+image.get_data(),"texture.json":info()})
	else:
		entries["clip.png"] = image.save_png_to_buffer()
	var server := world({"astc4x4":1} if packed else {})
	publish(server,"auras.astc4x4" if packed else "auras",{"483":{"Loop":true,"PosType":"head","item":item(server,zip(entries))}})
	return server

func check_auras():
	const Magic = preload("res://src/game/magic.gd")
	for packed in [true,false]:
		var source := client(aura_world(packed))
		var clip := await source.aura_clip(483)
		assert(clip.image.get_format()==(ASTC if packed else PNG) and clip.low==-152,str(clip))
		# Hình bị bỏ khỏi bộ nhớ rồi tải lại thì dùng số đã đọc.
		var digest:String = clip.sheet.digest
		clip.clear()
		source.lows[digest] = -99
		assert((await source.aura_clip(483)).low==-99)
		source.lows.clear()
		# Rời map đúng lúc luồng nền đang đọc hình: bỏ kết quả, trả đủ chỗ giữ, map sau vẫn tải được.
		var magic = Magic.new()
		magic.aura({1:7,3:483,4:0,5:-1,7:1},0,60.0)
		var job:Dictionary = magic.take()
		var batch:Dictionary = source.actors
		var late := []
		var load_late := func(): late.append(await source.aura_clip(483))
		load_late.call()
		while batch.gate.pending and not batch.get("sheets"):
			await process_frame
		assert(not late and batch.gate.pending==1,"phải còn đang đọc hình")
		source.retire_index()
		magic.clear()
		while not late:
			await process_frame
		assert(late==[{}] and batch.gate.pending==0 and batch.index.is_empty())
		magic.complete(job,late[0])
		assert(magic.clips.is_empty() and magic.pending.is_empty())
		assert((await source.aura_clip(483)).low==-152)
		source.free()

func check_browser():
	# Bản web dừng lại hỏi người chơi khi gói lỗi. Gói ASTC lỗi thì lấy PNG luôn, không hỏi.
	var server := world()
	server.erase(names(server,"layers-Stand.astc4x4",["Male/Armor/a"])[0])
	var source := client(server)
	source.animations.deferred = true
	assert(formats(await wear(source))==[PNG,ASTC] and not source.packages.prompt() and not source.packages.active)
	source.free()

func motion_pack(kind:String,changes:={}) -> PackedByteArray:
	var entries := {"clip.astc":clip(),"texture.json":info()} if kind else {"clip.png":picture("png")}
	entries["poses.json"] = "[[0,0,4,4,-2,-3],[4,0,4,4,-2,-3],[0,0,4,4,1,1]]".to_utf8_buffer()
	return zip(entries.merged(changes,true))

# Một quái đủ 8 hướng, một kỹ năng có Fly và FadeOut, một hiệu ứng.
func field(kinds:=["",".astc4x4"]) -> Dictionary:
	var server := {}
	publish(server,"layers",{"actions":{},"order":{},"textures":{"astc4x4":1}})
	for kind in kinds:
		for name in ["units","units-wound"]:
			publish(server,name+kind,{"keys":{"9":"wolf"},"clips":{"wolf":range(8).map(func(_i): return item(server,motion_pack(kind)))}})
		publish(server,"spells"+kind,{"7":{"LifeTime":2,"Fly":range(16).map(func(_i): return item(server,motion_pack(kind))),"FadeOut":[item(server,motion_pack(kind))]}})
		publish(server,"auras"+kind,{"5":{"Loop":true,"PosType":"ground","Layer":1,"item":item(server,motion_pack(kind))}})
	return server

# Hình của quái đứng, quái bị thương, kỹ năng, phần đi kèm của kỹ năng và hiệu ứng.
func show_all(source:Source) -> Array:
	source.asked.clear()
	var spell := await source.spell_clip(7,"Fly",3)
	var clips := [await source.unit_clip("9",2,"NormalStand"),await source.unit_clip("9",2,"Wound"),spell,
		spell.companion.clip if spell.has("companion") else {},await source.spell_clip(5,"Aura",0)]
	if spell:
		assert(spell.action.LifeTime==2 and spell.companion.phase=="FadeOut")
	assert(clips[4].is_empty() or (clips[4].loop and clips[4].ground))
	return clips

func looks(clips:Array) -> Array:
	return clips.map(func(data): return data.image.get_format() if data else -1)

func check_motion():
	var server := field()
	var source := client(server)
	var clips := await show_all(source)
	assert(looks(clips)==[ASTC,ASTC,ASTC,ASTC,ASTC],str(looks(clips)))
	assert(clips[0].frames.size()==3 and clips[0].frames[2]==[0.0,0.0,4.0,4.0,1.0,1.0])
	# Chỉ tải chỉ mục và gói ASTC.
	for name in ["units","units-wound","spells","auras"]:
		assert(source.asked.count(name+".astc4x4.json")==1 and not source.asked.has(name+".json"),name)
	assert(source.asked.count("layers.json")==1)
	source.free()
	# GPU không giữ được ASTC, tắt công tắc, hoặc chưa tải được layers.json.
	for mode in ["gpu","tắt","layers"]:
		server = field()
		if mode=="tắt":
			publish(server,"layers",{"actions":{},"order":{}})
		elif mode=="layers":
			server.erase("layers.json")
		source = client(server,mode!="gpu")
		assert(looks(await show_all(source))==[PNG,PNG,PNG,PNG,PNG],mode)
		assert(not source.asked.any(func(name): return "astc4x4" in name),mode)
		if mode=="layers":
			assert(source.texture_profile==null)
		source.free()
	# Máy chủ chưa có chỉ mục ASTC của quái, kỹ năng, hiệu ứng: dùng PNG, mỗi màn chỉ hỏi một lần.
	server = field([""])
	source = client(server)
	assert(looks(await show_all(source))==[PNG,PNG,PNG,PNG,PNG] and source.asked.count("units.astc4x4.json")==1)
	assert(looks(await show_all(source))==[PNG,PNG,PNG,PNG,PNG] and not source.asked.any(func(name): return "astc4x4" in name))
	source.free()
	# Gói ASTC hỏng, mất, hoặc chỉ mục thiếu mục: đúng gói đó dùng PNG và không thử lại trong màn.
	for mode in ["hỏng","mất","thiếu"]:
		server = field()
		var units := table(server,"units.astc4x4")
		var spells := table(server,"spells.astc4x4")
		var auras := table(server,"auras.astc4x4")
		if mode=="hỏng":
			units.clips.wolf[2] = item(server,motion_pack(".astc4x4",{"clip.astc":clip({4:8})}))
			spells["7"].FadeOut[0] = item(server,motion_pack(".astc4x4",{"poses.json":"[[6,0,4,4,0,0]]".to_utf8_buffer()}))
			auras["5"].item = item(server,motion_pack(".astc4x4",{"texture.json":info({"version":2})}))
		elif mode=="mất":
			for bad in [units.clips.wolf[2],spells["7"].FadeOut[0],auras["5"].item]:
				server.erase(bad.sha256+".zip")
		else:
			units.clips.wolf[2] = null
			spells["7"].erase("FadeOut")
			auras.erase("5")
		publish(server,"units.astc4x4",units)
		publish(server,"spells.astc4x4",spells)
		publish(server,"auras.astc4x4",auras)
		source = client(server)
		assert(looks(await show_all(source))==[PNG,ASTC,ASTC,PNG,PNG],mode)
		if mode!="thiếu":
			assert(looks(await show_all(source))==[PNG,ASTC,ASTC,PNG,PNG],mode)
			assert(not source.asked.has(units.clips.wolf[2].sha256+".zip"),mode)
		source.free()
	# Cả hai loại đều không có thì trả rỗng như trước.
	server = field()
	for name in ["units","units.astc4x4"]:
		server.erase(table(server,name).clips.wolf[2].sha256+".zip")
	source = client(server)
	assert((await source.unit_clip("9",2,"NormalStand")).is_empty())
	assert((await source.unit_clip("khác",2,"NormalStand")).is_empty() and (await source.spell_clip(99,"Fly",0)).is_empty())
	source.free()

# Bộ nhân vật dựng sẵn: mỗi động tác một tấm, texture.json có một mục cho mỗi tấm.
func outfit_pack(kind:String,changes:={}) -> PackedByteArray:
	var entries := {}
	var index := {}
	var infos := {}
	for sex in ["","Female-"]:
		for action in Loader.ACTIONS.slice(0,4):
			index[sex+action] = {"period":100,"count":1,"poses":range(8).map(func(_i): return [[0,0,4,4,-2,-3]])}
			infos[sex+action] = JSON.parse_string(info().get_string_from_utf8())
			entries[sex+action+("."+("astc" if kind else "png"))] = clip() if kind else picture("png")
	entries["index.json"] = JSON.stringify(index).to_utf8_buffer()
	if kind:
		entries["texture.json"] = JSON.stringify(infos).to_utf8_buffer()
	return zip(entries.merged(changes,true))

func base_pack(server:Dictionary,id:String,bytes:PackedByteArray,group:String) -> Dictionary:
	var row := item(server,bytes)
	server["memory/"+id+".zip"] = server[row.sha256+".zip"]
	return row.merged({"url":id+".zip","group":group},true)

func check_base():
	for mode in ["đủ","gpu","không chỉ mục","chỉ mục cũ","mục hỏng","mất","hỏng"]:
		var server := {}
		var doc := {"packs":{"actors":base_pack(server,"actors",outfit_pack(""),"required"),
			"outfit":base_pack(server,"outfit",outfit_pack(""),"optional")}}
		var packs := {}
		for id in doc.packs:
			var broken := {"FreeRun.astc":clip({4:8})} if mode=="hỏng" else {}
			packs[id] = {"source":doc.packs[id].sha256 if mode!="chỉ mục cũ" else "0".repeat(64),"item":item(server,outfit_pack(".astc4x4",broken))}
			if mode=="mục hỏng":
				packs[id].item.url = "http://other/x.zip"
		if mode!="không chỉ mục":
			publish(server,"base.astc4x4",packs)
		var source := client(server,mode!="gpu")
		# Mục ASTC có sẵn trong danh mục tải về thì không dùng, chỉ tin chỉ mục.
		doc.packs.actors.astc4x4 = {"sha256":"1".repeat(64),"size":1,"url":"regions/"+"1".repeat(64)+".zip"}
		await source.pack_base(doc)
		var packed:bool = mode in ["đủ","mất","hỏng"]
		assert(source.asked==([] if mode=="gpu" else ["base.astc4x4.json"]),mode)
		for id in doc.packs:
			assert(doc.packs[id].has("astc4x4")==packed and is_same(Source.Catalog.pack(doc,id),doc.packs[id])==not packed,mode)
		if mode=="mất":
			for id in packs:
				server.erase(packs[id].item.sha256+".zip")
		# Gói bắt buộc: thiếu thì về PNG và còn phải tải PNG.
		source.meter.plan([Source.Catalog.pack(doc,"actors")])
		assert(await source.packed_ready(doc,"actors")==(mode in ["đủ","hỏng"]),mode)
		if mode=="mất":
			assert(not doc.packs.actors.has("astc4x4") and source.meter.total==int(doc.packs.actors.size))
		# Gói tải thêm: luôn có hình, ASTC khi được, PNG khi không.
		source.active = doc
		source.asked.clear()
		var look:Dictionary = await source.outfit()
		assert(look.textures.size()==8 and look.clips.size()==8,mode)
		assert(look.textures.values().all(func(sheet): return sheet.get_format()==(ASTC if mode=="đủ" else PNG)),mode)
		assert(source.asked.has("memory/outfit.zip")==(mode!="đủ"),mode+str(source.asked))
		source.free()

func check_old():
	# Gói cũ không có texture.json, kể cả WebP, và gói PNG xếp chặt.
	var loader := Loader.new()
	for bytes in [png_pack("png",false),png_pack("webp",false),png_pack()]:
		var path := "user://texture-profile-old.zip"
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_buffer(bytes)
		file.close()
		var data := loader.component(path)
		assert(data and data.image.get_size()==Vector2(8,12) and data.frames[0].has(5))
		DirAccess.remove_absolute(path)

func verify():
	check_probe()
	await check_choice()
	await check_cache()
	await check_fallback()
	await check_index()
	await check_auras()
	await check_browser()
	await check_motion()
	await check_base()
	check_old()
	for sha in written:
		if FileAccess.file_exists("user://content/"+sha+".zip"):
			DirAccess.remove_absolute("user://content/"+sha+".zip")
	DirAccess.remove_absolute("user://texture-profile.zip")
	print("PASS texture profiles")
	quit()
