extends SceneTree

# Lớp tách rời của map (KiemTheMobile#368): đọc gói, đổi ô nền cùng khung với cây, xếp trước sau, tán mờ, bản đồ nhỏ.
# Gói dựng tại chỗ, không cần gói nội dung.
const Content = preload("res://src/infra/content/module.gd")
const Reading = preload("res://src/infra/content/layer_reading.gd")
const Scene = preload("parts/client_scene.gd")
const Prop = preload("res://src/game/stage/contract/prop.gd")
const Scenery = preload("res://src/game/scenery.gd")
const Sprites = preload("res://src/game/stage/sprites.gd")
const Opacity = preload("res://src/game/opacity.gd")
const Radar = preload("res://src/ui/radar.gd")
const HERE := 5
const THERE := 118
const OTHER := 6
const QUALITY := 14
const STEP := 1.0/60.0
# Map 4000x3000, mask nhỏ hơn 4 lần. Cây ở (1000,1000)-(1200,1200) tính từ trên xuống, chân ở y=1180.
const HIGH := 3000.0

class Packs extends "res://src/infra/content/updater.gd":
	var online := true
	var source := {}
	func fetch(url:String,_limit:int,destination:="",_progress:Dictionary={}) -> Array:
		await get_tree().process_frame
		if not online or not source.has(url.get_file()):
			return []
		var file := FileAccess.open(destination,FileAccess.WRITE)
		file.store_buffer(source[url.get_file()])
		file.close()
		return [PackedByteArray()]

# Đếm lần băm SHA trên luồng chính.
class Store extends "res://src/infra/content/cache_store.gd":
	var hashed := 0
	func verified(file:String,entry:Dictionary) -> bool:
		hashed += 1
		return super(file,entry)

var sheet := PackedByteArray()
var leaf := PackedByteArray()

func _initialize():
	verify.call_deferred()

func picture(size:Vector2i,color:Color,lossy:=false) -> PackedByteArray:
	var image := Image.create_empty(size.x,size.y,false,Image.FORMAT_RGB8 if lossy else Image.FORMAT_RGBA8)
	image.fill(color)
	return image.save_webp_to_buffer(lossy)

func tree(changes:={}) -> Dictionary:
	return {"f":"cay-0","x":1000,"y":1000,"w":200,"h":200,"cx":1100,"cy":1180,"loai":"cay","hoa":false}.merged(changes,true)

func document(changes:={}) -> Dictionary:
	return {"ban":1,"ti_le":4,"huong":[2,1,2000],"o":256,"o_dong":[[0,0],[1,0]],"khoi":[[10,20]],"den":[[30,40]],"hoa":[[50,60,70]],
		"lay":[tree(),tree({"f":"co-0","x":2000,"y":500,"cx":2010,"cy":900,"loai":"co","dinh":30})]}.merged(changes,true)

# Nước chỉ có ở ô [0,0]; ô [1,0] chỉ có lá.
func water_mask() -> PackedByteArray:
	var image := Image.create_empty(1000,750,false,Image.FORMAT_RGB8)
	image.fill(Color(0,0.5,0))
	image.fill_rect(Rect2i(8,8,40,40),Color(1,0.5,0))
	return image.save_webp_to_buffer()

func zip(entries:Dictionary) -> PackedByteArray:
	var path := "user://thu-goi.zip"
	var packer := ZIPPacker.new()
	assert(packer.open(path)==OK)
	for name in entries:
		packer.start_file(name)
		packer.write_file(entries[name])
		packer.close_file()
	packer.close()
	return FileAccess.get_file_as_bytes(path)

func pack(doc:Variant=null,changes:={}) -> PackedByteArray:
	var flow := PackedByteArray()
	flow.resize(8)
	flow.encode_s16(0,32767)
	flow.encode_s16(6,-32767)
	var entries := {"effects.json":JSON.stringify(doc if doc!=null else document()).to_utf8_buffer(),"t1.webp":sheet,"cay-0.webp":leaf,"co-0.webp":leaf,
		"mask.webp":water_mask(),"huong.bin":flow}
	entries.merge(changes,true)
	for name in entries.keys():
		if entries[name]==null:
			entries.erase(name)
	return zip(entries)

func item(bytes:PackedByteArray) -> Dictionary:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	var digest := hash.finish().hex_encode()
	return {"url":"regions/%s.zip"%digest,"size":bytes.size(),"sha256":digest}

func library() -> Content.Library:
	var result = preload("res://src/infra/content/library.gd").new()
	result.packs.free()
	result.packs = Packs.new()
	result.add_child(result.packs)
	result.packs.settings = {"origin":"http://thu/"}
	return result

func offer(store,map:int,bytes:PackedByteArray) -> Dictionary:
	var entry := item(bytes)
	store.packs.source[entry.url.get_file()] = bytes
	store.packs.region_layers[map] = entry
	return entry

func verify():
	var ground := Image.create_empty(2048,2048,false,Image.FORMAT_RGB8)
	ground.fill(Color(0.2,0.4,0.2))
	sheet = ground.save_webp_to_buffer(true)
	leaf = picture(Vector2i(200,200),Color(0.1,0.6,0.1,1))
	await reading()
	await checking()
	covering()
	ordering()
	fading()
	swaying()
	small_map()
	await journey()
	print("PASS scenery: gói lớp, đổi ô nền cùng khung, xếp theo chân, tán mờ, cây lay, bản đồ nhỏ")
	quit()

# --- Đọc gói ---
func reading():
	var store = library()
	root.add_child(store)
	var layers := Content.make_layers(store)
	assert((await layers.open(HERE)).is_empty() and layers.tile_ids().is_empty(),"map không khai gói")
	var good := pack()
	var entry := offer(store,HERE,good)
	store.packs.online = false
	assert((await layers.open(HERE)).is_empty(),"tải lỗi")
	store.packs.online = true
	# File trong máy bị hỏng thì tải lại.
	var broken := FileAccess.open(store.packs.store.path(entry),FileAccess.WRITE)
	broken.store_string("hỏng")
	broken.close()
	var data := await layers.open(HERE)
	assert(data.keys()==Content.MapLayers.KEYS.keys() and data.map==HERE)
	assert(data.props.size()==2 and data.props[0].keys()==Content.MapLayers.KEYS.props)
	var first:Dictionary = data.props[0]
	assert(first.kind=="cay" and first.box==Rect2(1000,HIGH-1200,200,200) and first.foot==Vector2(1100,HIGH-1180) and first.hinge==-1.0)
	assert(first.image.get_size()==Vector2(200,200) and first.image.get_image().has_mipmaps())
	assert(data.props[1].kind=="co" and data.props[1].hinge==30.0)
	offer(store,THERE,pack(document({"lay":[tree({"loai":"che"}),tree({"loai":"che","ro":true}),tree({"ro":true})]})))
	var walls:Array = (await layers.open(THERE)).props.map(func(row): return row.kind)
	assert(walls==["che","che_manh","cay"],str(walls))
	data = await layers.open(HERE)
	first = data.props[0]
	assert(data.water.keys()==Content.MapLayers.KEYS.water and data.water.area==Rect2(0,0,4000,HIGH))
	assert(data.water.cells==[Rect2(0,HIGH-256,256,256)],"bỏ ô chỉ có lá")
	assert(data.water.flow_area==Rect2(0,HIGH-2000,4000,2000))
	var flow:Image = data.water.flow.get_image()
	assert(is_equal_approx(flow.get_pixel(0,0).r,1.0) and is_equal_approx(flow.get_pixel(1,0).g,-1.0))
	assert(data.smoke==PackedVector2Array([Vector2(10,HIGH-20)]) and data.lamps==PackedVector2Array([Vector2(30,HIGH-40)]))
	assert(data.petals==PackedVector3Array([Vector3(50,HIGH-60,70)]))
	assert(layers.tile_ids()==[1])
	assert(layers.tiles([1],[]).is_empty(),"lần đầu không giải nén trong khung")
	var waited := 0
	while layers.tiles([1],[]).is_empty():
		waited += 1
		assert(waited<600)
		await process_frame
	assert(layers.tiles([1,2],[]).keys()==[1] and layers.tiles([1],[]).size()==1)
	layers.close()
	assert(layers.tile_ids().is_empty() and layers.tiles([1],[]).is_empty())
	# Đóng hoặc mở map khác trong lúc chờ.
	var answers := []
	collect(layers,HERE,answers)
	layers.close()
	collect(layers,HERE,answers)
	collect(layers,HERE,answers)
	while answers.size()<3:
		await process_frame
	assert(answers.filter(func(row): return not row.is_empty()).size()==1 and layers.tile_ids()==[1])
	# Bản web giải nén từng vật trên luồng chính.
	var lazy := Reading.new()
	lazy.path = store.packs.store.path(entry)
	lazy.check = false
	lazy.whole = false
	lazy.execute()
	assert(lazy.reason.is_empty() and lazy.items.size()==2 and lazy.items[0].image==null)
	var many := []
	for i in Content.MapLayers.MAX_PROPS+1:
		many.append(tree())
	var huge := []
	for i in 5:
		huge.append(tree({"w":2000,"h":2000}))
	for bad in [pack(document({"ban":2})),pack(document({"lay":many})),pack(document({"lay":huge})),pack(document({"lay":[]})),
			pack(document({"lay":[tree({"w":100})]})),pack(document({"lay":[tree({"cy":"x"})]})),pack(document({"lay":[tree({"f":"thieu"})]})),
			pack(document({"huong":[9,9,9]})),pack(null,{"cay-0.webp":"x".to_utf8_buffer()}),pack(null,{"mask.webp":null}),
			pack(null,{"t1.webp":null}),pack(null,{"effects.json":"[".to_utf8_buffer()}),"không phải zip".to_utf8_buffer()]:
		offer(store,OTHER,bad)
		assert((await layers.open(OTHER)).is_empty() and layers.tile_ids().is_empty(),"gói hỏng hoặc vượt mức thì bỏ cả gói")
	store.packs.region_layers[OTHER] = {"url":"../x.zip","size":1,"sha256":"a"}
	assert((await layers.open(OTHER)).is_empty(),"mục layers sai dạng")
	# Ô nền hỏng: rỗng tới khi mở lại.
	offer(store,OTHER,pack(null,{"t1.webp":"x".to_utf8_buffer()}))
	assert(not (await layers.open(OTHER)).is_empty())
	for i in 30:
		assert(layers.tiles([1],[]).is_empty())
		await process_frame
	assert(layers.tile_ids().is_empty())
	layers.close()
	store.free()
	print("PASS gói lớp: đọc, tọa độ, tải lại, hỏng, vượt mức, hủy")

# Gói không bắt buộc: SHA kiểm ở luồng nền, gói tải về sai nội dung thì không nhận.
func checking():
	var library := library()
	root.add_child(library)
	var packs = library.packs
	packs.store = Store.new()
	# Đóng lại lần nữa thì ZIP mang giờ mới, SHA khác, nên dùng đúng gói này cho cả hai lần tải.
	var good := pack(document({"den":[[1,1]]}))
	var entry := offer(library,HERE,good)
	var path:String = packs.store.path(entry)
	DirAccess.remove_absolute(path)
	packs.source[entry.url.get_file()] = "khác".to_utf8_buffer()
	assert(not await packs.ensure(entry,{"optional":true}) and not FileAccess.file_exists(path),"gói sai nội dung")
	packs.source[entry.url.get_file()] = good
	assert(await packs.ensure(entry,{"optional":true}) and FileAccess.file_exists(path))
	packs.online = false
	assert(await packs.ensure(entry,{"optional":true}) and packs.store.hashed==0,"không băm trên luồng chính")
	assert(await packs.ensure(entry,{}) and packs.store.hashed==1)
	library.free()

func collect(layers,id:int,out:Array):
	out.append(await layers.open(id))

# --- Tán che và mờ ---
func prop(kind:String,box:Rect2,foot:Vector2) -> Prop:
	var result := Prop.new()
	result.kind = kind
	result.box = box
	result.foot = foot
	result.image = ImageTexture.create_from_image(Image.create_empty(4,4,false,Image.FORMAT_RGBA8))
	return result

func covering():
	var canopy := prop("cay",Rect2(1000,1000,200,200),Vector2(1100,1020))
	# [chỗ đứng, có mờ]
	for row in [[Vector2(1100,1021),true],[Vector2(1100,1020),false],[Vector2(1100,1019),false],[Vector2(1100,1179),true],
			[Vector2(1100,1180),false],[Vector2(1016,1100),true],[Vector2(1015,1100),false],[Vector2(1184,1100),true],[Vector2(1185,1100),false]]:
		assert(Scenery.covers(canopy,row[0])==row[1],str(row))
	assert(not Scenery.covers(prop("lau",canopy.box,canopy.foot),Vector2(1100,1100)) and not Scenery.covers(prop("co",canopy.box,canopy.foot),Vector2(1100,1100)))
	# Nhà, tường mờ như tán cây; rào, cột đèn thì không.
	assert(Scenery.covers(prop("che",canopy.box,canopy.foot),Vector2(1100,1100)) and not Scenery.covers(prop("che_manh",canopy.box,canopy.foot),Vector2(1100,1100)))
	# Cây cao: đầu còn thấp hơn tán thì chưa mờ.
	var tall := prop("tre",Rect2(1000,1000,200,600),Vector2(1100,1020))
	assert(not Scenery.covers(tall,Vector2(1100,1070)) and Scenery.covers(tall,Vector2(1100,1072)))
	# Vùng khuất làm mờ một nửa; sau tán đã mờ thì vẽ rõ, tàng hình vẫn giữ.
	var shade := Opacity.new(0)
	shade.sample(1000,Vector2.ZERO,PackedByteArray([1]),1)
	assert(shade.shown()==0.5)
	shade.cleared = true
	assert(shade.shown()==1.0 and shade.tint(Color.WHITE).a==1.0)
	shade.concealed = true
	shade.sample(2000,Vector2.ZERO,PackedByteArray([1]),1)
	assert(shade.shown()==0.5)
	shade.sample(3000,Vector2.ZERO,PackedByteArray([2]),1)
	assert(shade.shown()==0.5)

# --- Xếp trước sau ---
func ordering():
	var origin := Vector2(0,1000)
	# Người đang chạy có depth 0; đồ đang tung lên; hiệu ứng gắn với người.
	var runner := {"id":7,"depth":0.0}
	var drop := {"world":Vector2(0,400),"foot":Vector2(0,520)}
	var aura := {"effect":true,"owner":7,"ground":false}
	var leader = null
	var units := [[Vector2(0,500.4),aura],[Vector2(0,400),drop],[Vector2(0,500),runner],[Vector2(0,480),leader,0.0]]
	Sprites.order(units,origin,{7:500.0},true)
	assert(units.map(func(row): return row[1])==[leader,runner,aura,drop])
	var props = preload("res://src/game/stage/props.gd").new()
	var back := prop("cay",Rect2(0,520,100,100),Vector2(50,520))      # chân ở 480 trên màn, bằng người dẫn đầu
	var front := prop("cay",Rect2(0,490,100,100),Vector2(50,490))     # chân ở 510
	var away := prop("cay",Rect2(5000,490,100,100),Vector2(5050,490))
	props.sample({"scenery":[front,back,away],"origin":origin,"area":Rect2(-100,0,1000,1000),"elapsed":0.0})
	assert(props.visible==[front,back])
	props.arrange(units)
	assert(units.map(func(row): return row[1])==[back,leader,runner,aura,front,drop])

func fading():
	var props = preload("res://src/game/stage/props.gd").new()
	var canopy := prop("cay",Rect2(0,0,100,100),Vector2(50,10))
	var frame := {"scenery":[canopy],"origin":Vector2.ZERO,"area":Rect2(-500,-500,1000,1000),"elapsed":1.0}
	props.sample(frame)
	assert(props.fades.is_empty())
	canopy.faded = true
	var seen := [1.0]
	for i in 13:
		frame.elapsed += STEP
		props.sample(frame)
		assert(props.fades[canopy]<=seen.back() and seen.back()-props.fades[canopy]<0.06,"mờ dần, không nhảy")
		seen.append(props.fades[canopy])
	assert(is_equal_approx(seen.back(),Prop.FADED))
	canopy.faded = false
	for i in 13:
		frame.elapsed += STEP
		props.sample(frame)
	assert(props.fades.is_empty())
	props.sample({"elapsed":9.0})
	assert(props.visible.is_empty() and props.boxes.is_empty())

# Cây lay bằng shader chung với vũ khí phát sáng. Máy test không có GPU nên ở đây chỉ kiểm tham số đưa vào shader.
func swaying():
	var stage:Node2D = preload("res://src/game/stage/sprites.gd").new()
	# Trình vẽ giả của máy test không giữ dữ liệu của MultiMesh, nên ghi lại lúc đưa vào.
	var props := Swayed.new()
	stage.props = props
	var bamboo := prop("tre",Rect2(100,50,80,300),Vector2(140,70))
	var flag := prop("co",Rect2(300,50,60,90),Vector2(330,60))
	flag.hinge = 12.0
	var tower := prop("thap",Rect2(500,50,60,90),Vector2(530,60))
	var wall := prop("che",Rect2(600,50,60,90),Vector2(630,60))
	var fence := prop("che_manh",Rect2(700,50,60,90),Vector2(730,60))
	var frame := {"scenery":[bamboo,flag,tower,wall,fence],"origin":Vector2.ZERO,"area":Rect2(-1000,-1000,3000,3000),"elapsed":3.0,"display":[]}
	stage.render(frame)
	assert(stage.material==stage.shine.material and stage.material.get_shader_parameter("wind_time")==3.0)
	assert(props.sent[bamboo]==Color(0,280,-1,2),"thứ tự, chỗ chân tính từ mép trên, không bản lề")
	assert(props.sent[flag]==Color(1,80,12,2))
	assert(props.meshes[tower]==null and preload("res://src/game/stage/props.gd").strange.has("thap"),"loại lạ vẽ đứng yên và ghi log")
	assert(props.meshes[wall]==null and props.meshes[fence]==null and preload("res://src/game/stage/props.gd").strange.size()==1,"nhà và rào đứng yên, không ghi log")
	var mesh:MultiMesh = props.meshes[bamboo]
	# Vật khác ra khỏi khung không làm đổi pha của vật còn lại.
	props.sent.clear()
	props.meshes.clear()
	frame.area = Rect2(250,-1000,200,3000)
	frame.elapsed = 4.0
	stage.render(frame)
	assert(props.visible==[flag] and props.meshes.keys()==[flag])
	frame.area = Rect2(-1000,-1000,3000,3000)
	stage.render(frame)
	assert(props.meshes[bamboo]!=mesh and props.sent[bamboo].r==0 and props.sent[flag].r==1)
	# Giờ của gió quay vòng đúng chu kỳ chung của mọi nhịp trong shader.
	var period:float = props.PERIOD
	frame.elapsed = 5.0+period*40
	stage.render(frame)
	assert(absf(stage.material.get_shader_parameter("wind_time")-5.0)<0.001)
	var waves := RegEx.create_from_string("\\bt \\* ([0-9.]+)").search_all(stage.material.shader.code)
	assert(waves.size()>=9)
	for wave in waves:
		var turns := wave.get_string(1).to_float()*period/TAU
		assert(absf(turns-roundf(turns))<0.0001,"nhịp %s không khớp chu kỳ"%wave.get_string(1))
	stage.render({"origin":Vector2.ZERO,"area":Rect2(),"elapsed":6.0,"display":[]})
	assert(stage.material==null and props.meshes.is_empty(),"map thường không bật shader")
	stage.free()

func small_map():
	var radar := Radar.new()
	root.add_child(radar)
	var picture := ImageTexture.new()
	var data := {"focus":Vector2.ZERO,"allowed":true,"rows":[],"tasks":{},"sources":{}}
	radar.refresh(data,{},{},{},1,0,[[picture,Rect2(0,0,10,10)]])
	assert(radar.props.size()==1)
	radar.refresh(data,{},{},{},1,0)
	assert(radar.props.is_empty())
	radar.free()

# --- Cả đường đi: ui, game, infra ---
class Quiet extends "res://src/infra/network/driver.gd":
	func _process(_delta):
		pass
	func write_frame(_packet:PackedByteArray) -> Error:
		return OK

var client
var layers
var counts := {}
var seen := {}

func definition() -> Dictionary:
	return {"Name":"Thử","Width":4000,"Height":3000,"PartWidth":2048,"PartHeight":2048,"HorizontalCount":2,"VerticalCount":2,"ShowMiniMap":true}

# Như infra và server: map đã đọc xong, vào cảnh.
func enter(map:int):
	var cells := PackedByteArray()
	cells.resize(256*256)
	cells.fill(1)
	client.infra.services.loaded_map = map
	client.infra.services.pending = {"id":map,"side":256,"bounds":[4000,3000,200,150],"mask":cells,"zones":cells,
		"markers":{"npc":[],"monster":[],"gather":[],"portal":[]}}
	client.link.phase = "playing"
	client.phase = "loading_region"
	client.game.desk.phase = "loading_region"

# Một khung của client. Nền đã bỏ cây thì phải có vật, nền còn cây thì không được có vật.
func tick(what:String):
	client.step(STEP)
	var field = client.field
	var bare:Dictionary = client.infra.content().layers.sheets.visible if client.infra.content().layers else {}
	var ground:Dictionary = field.terrain.tiles()
	var stripped := ground.keys().filter(func(id): return bare.get(id)==ground[id]).size()
	var drawn:int = field.stage.sprites.props.visible.size()
	var known:Array = client.infra.content().layers.tile_ids() if client.infra.content().layers else []
	assert(stripped==0 or stripped==ground.keys().filter(func(id): return id in known).size(),what+": trộn ô có cây với ô bỏ cây")
	if ground.has(1):
		assert((stripped>0)==(drawn>0),"%s: %d ô bỏ cây, %d vật"%[what,stripped,drawn])
	else:
		assert(drawn==0,what+": không có nền mà vẫn vẽ cây")
	# Nước đi cùng cây: chỉ hiện khi có cây, và chỉ giữ ảnh khi còn giữ cây.
	var water = field.water
	assert(water.visible==(drawn>0) and water.data.is_empty()==client.game.world.scenery.props.is_empty(),what+": nước")
	assert(drawn==0 or water.used==ground and water.position.is_equal_approx(field.state.origin-Vector2(0,HIGH)),what+": nước lệch nền")
	var air = field.air
	assert(air.visible==(drawn>0) and air.places.is_empty()==client.game.world.scenery.props.is_empty(),what+": khói, đèn, hoa")
	# Mất kết nối thì bản đồ nhỏ đứng hình với ô nền và cây của khung cuối.
	var radar = client.view.radar
	for image in bare.values():
		seen[image.get_instance_id()] = true
	assert(radar.props.is_empty()==(radar.tiles.values().filter(func(image): return seen.has(image.get_instance_id())).is_empty()),what+": bản đồ nhỏ")
	counts[what+(" có" if drawn else " không")] = true
	return drawn

func pass_frames(what:String,count:int):
	for i in count:
		tick(what)
		await process_frame

func until_hidden(what:String):
	for i in 600:
		if not tick(what):
			return
		await process_frame
	assert(false,what+": không tắt được cây")

func until_shown(what:String):
	for i in 600:
		if tick(what):
			return
		await process_frame
	var game = client.game.world
	assert(false,"%s: không thấy vật, đã xin %d, có %d vật, bare %s, chất lượng %d"%[what,game.scenery.asked,game.scenery.props.size(),game.wanted.bare,client.field.display[QUALITY]])

func journey():
	client = Scene.new(Quiet.new())
	root.add_child(client)
	var services = client.infra.services
	var store = library()
	services.library.free()
	services.library = store
	services.add_child(store)
	var field = client.field
	field.visuals = {"portraits":{},"effects":{},"cues":{"male":{},"female":{}},"elements":{},"factions":{}}
	field.upgrades = {"levels":{}}
	field.tables = {"maps":{str(HERE):definition(),str(OTHER):definition()}}
	var plain := {}
	for id in range(1,5):
		plain["t%d.webp"%id] = sheet
	var images := FileAccess.open("user://thu-nen.zip",FileAccess.WRITE)
	images.store_buffer(zip(plain))
	images.close()
	assert(store.packs.loader.switch_images("user://thu-nen.zip",4))
	offer(store,HERE,pack(null,{"t3.webp":sheet}))
	var driver = client.link.driver
	driver.role_id = 1
	driver.active = true
	driver.spawn = Vector2(1100,HIGH-1100)
	var pose := ImageTexture.create_from_image(Image.create_empty(64,64,false,Image.FORMAT_RGBA8))
	var poses := []
	for i in 64:
		poses.append([[0,0,32,32,0,0]])
	var leader := {}
	var pictures := {}
	for action in ["FreeNormalStand","MeleeWNormalStand"]:
		leader[action] = {"period":100,"count":8,"poses":poses}
		pictures[action] = pose
	field.clips = leader
	field.stage.load_art(pictures,leader,{})
	for name in ["Joytick","Joytick_Click","Bottom_Icon_NhanVat","Bottom_Icon_KyNang","Background_Level","Avarta_Class"]:
		client.view.hud.textures[name] = pose

	enter(HERE)
	await until_shown("vào map")
	assert(counts.has("vào map không"),"chưa có gói thì vẽ nền thường")
	await pass_frames("đứng yên",5)
	assert(not counts.has("đứng yên không"))
	assert(field.stage.sprites.props.fades.size()==1 and field.conditions.opacity.cleared,"đứng sau tán thì tán mờ")
	field.display[5] = 1
	await pass_frames("ẩn nhân vật",20)
	assert(field.stage.sprites.props.fades.is_empty() and not field.conditions.opacity.cleared,"nhân vật ẩn thì tán rõ")
	field.display[5] = 0
	# Tắt, bật thiết lập. Tắt rồi bật ngay khung sau cũng phải có lại cây.
	var kept:WeakRef = weakref(field.stage.sprites.props.visible[0].image)
	# Ô thường giải nén ở luồng nền rồi mới thay, không giải nén trong khung.
	var reader := Reader.new()
	store.packs.loader.map_tiles = reader
	field.display[QUALITY] = 0
	assert(tick("tắt")>0,"chưa có ô thường thì còn giữ cây")
	await until_hidden("tắt")
	assert(field.terrain.tiles().has(1) and field.terrain.tiles().has(3) and reader.inside==0,"giải nén %d ô ngay trong khung"%reader.inside)
	await pass_frames("đã tắt",3)
	assert(not counts.has("đã tắt có"))
	assert(kept.get_ref()==null and client.infra.content().layers.tile_ids().is_empty(),"tắt thì trả bộ nhớ")
	field.display[QUALITY] = 1
	await until_shown("bật lại")
	field.display[QUALITY] = 0
	tick("tắt nhanh")
	field.display[QUALITY] = 1
	await until_hidden("bật nhanh")
	await until_shown("bật nhanh")
	# Tắt khi gói còn đang đọc.
	field.display[QUALITY] = 0
	await until_hidden("tắt lần nữa")
	field.display[QUALITY] = 1
	await pass_frames("đang đọc",2)
	field.display[QUALITY] = 0
	await pass_frames("tắt khi đang đọc",60)
	assert(not counts.has("tắt khi đang đọc có") and client.game.world.scenery.props.is_empty())
	field.display[QUALITY] = 1
	await until_shown("sau khi hủy")

	# Bản này ui còn giữ khi mất kết nối, lúc game đã bỏ vật.
	assert(client.ui.window.last.has("hero") and not client.ui.window.last.has("scenery"),"ui giữ hình cây")
	# Đứng hay chạy đều xếp theo chỗ chân: Unity đặt depth của người đang chạy về 0, tức là nổi lên trên cây.
	var props := Watched.new()
	field.stage.sprites.props = props
	await pass_frames("xếp lớp",3)
	# Cứ 200 ms game lấy lại depth của người đứng yên. Hoãn nhịp đó để nó không rơi đúng khung này.
	field.background.samples[field.local_actor].next = Time.get_ticks_msec()+60000
	field.conditions.opacity.depth = 0.0
	tick("đang chạy")
	assert(field.state.depth==0.0)
	field.stage.sprites.queue_redraw()
	await process_frame
	await process_frame
	assert(props.feet and props.feet[0]==field.state.origin.y-field.hero.y,"chỗ chân của nhân vật: %s"%[props.feet])

	# Sang map không có gói rồi quay lại. Rời map là bỏ hẳn hình, kể cả bản ui giữ của khung cuối.
	kept = weakref(props.visible[0].image)
	client.link.phase = "loading_region"
	await pass_frames("đang chuyển map",3)
	assert(kept.get_ref()==null,"rời map mà còn giữ hình cây")
	assert(not counts.has("đang chuyển map có"))
	enter(OTHER)
	await pass_frames("map thường",60)
	assert(not counts.has("map thường có"))
	client.link.phase = "loading_region"
	tick("chuyển về")
	enter(HERE)
	await until_shown("về map có gói")
	# Đổi map ngay trong một khung.
	enter(OTHER)
	await pass_frames("đổi thẳng",30)
	assert(not counts.has("đổi thẳng có"))
	enter(HERE)
	await until_shown("đổi thẳng về")
	# Mất kết nối còn thấy cảnh cũ: vẽ nền thường.
	client.link.phase = "disconnected"
	await pass_frames("mất kết nối",5)
	assert(not counts.has("mất kết nối có"))
	enter(HERE)
	await until_shown("nối lại")

	# Rời map, rồi đổi map liên tiếp, lúc gói còn đang mở.
	var content = client.infra.content()
	for wait in [1,2,4,7]:
		client.link.phase = "loading_region"
		await pass_frames("chờ map",3)
		enter(HERE)
		await pass_frames("đang mở",wait)
		assert(content.layered==HERE,"gói phải đang mở")
		client.link.phase = "loading_region"
		await pass_frames("rời lúc đang mở",40)
		assert(not counts.has("rời lúc đang mở có") and content.layered==0 and content.layers.tile_ids().is_empty()
			and client.game.world.scenery.props.is_empty(),"rời map lúc đang mở mà còn giữ gói")
	for i in 12:
		enter([HERE,OTHER][i%2])
		await pass_frames("đổi map liên tiếp",i%4+1)
	enter(HERE)
	await until_shown("sau khi đổi liên tiếp")
	enter(OTHER)
	await pass_frames("dừng ở map thường",40)
	assert(not counts.has("dừng ở map thường có") and content.layers.tile_ids().is_empty())

	# Vào ra nhiều lần không giữ lại gì.
	var first := await round_trip()
	for i in 5:
		await round_trip()
	var last := await round_trip()
	assert(last<=first+2,"rò bộ nhớ: %d rồi %d đối tượng"%[first,last])

	# Ô hỏng giữa chừng: cùng khung đó về nền thường, không còn cây.
	enter(HERE)
	await until_shown("trước khi hỏng")
	client.infra.content().layers.sheets.map_tiles.failed = 1
	assert(tick("ô hỏng")==0)
	await pass_frames("ô hỏng",10)
	assert(not counts.has("ô hỏng có") and client.link.phase=="playing","không đưa người chơi ra khỏi map")

	client.link.phase = "guest"
	await pass_frames("rời game",5)
	assert(not counts.has("rời game có") and client.game.world.scenery.props.is_empty())
	client.free()
	print("PASS vào map, tắt bật, đổi map, mất kết nối, rời game: ",counts.size()," trạng thái, không khung nào lệch")

# Đếm ô giải nén ngay trong khung.
class Reader extends "res://src/infra/content/map_tiles.gd":
	var inside := 0
	func decode(archive:ZIPReader,id:int) -> Image:
		inside += 1
		return super(archive,id)

class Swayed extends "res://src/game/stage/props.gd":
	var sent := {}
	func custom(prop:Prop,index:int) -> Color:
		sent[prop] = super(prop,index)
		return sent[prop]

# Ghi chỗ chân mà cảnh đưa vào danh sách xếp lớp, trước khi thêm vật.
class Watched extends "res://src/game/stage/props.gd":
	var feet := []
	func arrange(units:Array):
		feet = units.map(func(row): return row[2].x)
		super(units)

# Vào map, thấy cây, rời map. Trả số đối tượng.
func round_trip() -> int:
	enter(HERE)
	await until_shown("vào ra")
	client.link.phase = "loading_region"
	await pass_frames("ra map",3)
	return int(Performance.get_monitor(Performance.OBJECT_COUNT))
