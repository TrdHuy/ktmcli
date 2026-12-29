# Gói lớp của map: layer_reading.gd đọc mọi thứ trừ ô nền ở luồng nền, bộ đọc ô của Library giải nén ô đã bỏ cây.
extends "contract/map_layers.gd"

const Reading = preload("layer_reading.gd")
const Jobs = preload("background_jobs.gd")
const Loader = preload("asset_loader.gd")
const Region = preload("region.gd")
# Nguồn không gửi thêm byte nào trong chừng này thì thôi chờ, map vẽ như thường.
const PATIENCE_MS := 20000

var library
var sheets := Loader.new()
var numbers := []
var opened := false
var map := 0
# Đổi mỗi lần open() và close(): lần chờ cũ thấy khác thì bỏ kết quả.
var turn := 0
var ready := false             # đã có lần đủ ô
var preparing := false

func _init(source):
	library = source

func open(id:int) -> Dictionary:
	close()
	var mine := turn
	var packs = library.packs
	var item = packs.region_layers.get(id)
	if item==null:
		return fallback(id,"none")
	if not Region.item(item):
		return fallback(id,"broken")
	var work := await read(packs.store.path(item),item,true)
	if mine==turn and not work.verified:
		if not await packs.ensure(item,{"optional":true,"patience_ms":PATIENCE_MS}):
			return fallback(id,"download") if mine==turn else {}
		if mine==turn:
			work = await read(packs.store.path(item),item,false)
	if mine!=turn:
		return {}
	if work.reason:
		return fallback(id,work.reason)
	opened = sheets.terrain.open(work.path)==OK
	if not opened:
		return fallback(id,"broken")
	map = id
	var result := await publish(work,mine)
	if mine!=turn:
		return {}
	numbers = Array(work.numbers)
	print("SCENERY_READY map=%d props=%d tiles=%d"%[id,result.props.size(),numbers.size()])
	return result

func read(path:String,item:Dictionary,check:bool) -> Reading:
	var work := Reading.new()
	work.path = path
	work.digest = item.sha256
	work.size = int(item.size)
	work.check = check
	work.whole = not OS.has_feature("web")
	await Jobs.run(work)
	return work

# Mỗi khung một ảnh. Ảnh trong bộ nhớ thường bỏ ngay khi GPU đã nhận.
func publish(work:Reading,mine:int) -> Dictionary:
	var result := {"map":map,"props":[],"water":{},"smoke":work.smoke,"lamps":work.lamps,"petals":work.petals}
	for item in work.items:
		if item.image==null and not Reading.decode(sheets.terrain,item):
			return fallback(map,"broken")
		var image := await upload(item.image)
		item.image = null
		if mine!=turn:
			return {}
		result.props.append({"kind":item.kind,"image":image,"box":item.box,"foot":item.foot,"hinge":item.hinge})
	if work.cells:
		result.water = {"area":work.area,"mask":await upload(work.mask),"flow":await upload(work.flow),
			"flow_area":work.flow_area,"cells":Array(work.cells)}
	return result

func upload(image:Image) -> Texture2D:
	var texture := ImageTexture.create_from_image(image)
	await Engine.get_main_loop().process_frame
	return texture

func fallback(id:int,reason:String) -> Dictionary:
	print("SCENERY_FALLBACK map=%d reason=%s"%[id,reason])
	close()
	return {}

func tile_ids() -> Array:
	return numbers

func tiles(ids:Array,margin:Array) -> Dictionary:
	if numbers.is_empty():
		return {}
	var wanted := ids.filter(func(id): return id in numbers)
	if not ready:
		var missing := wanted.filter(func(id): return id not in margin and not sheets.visible.has(id))
		if missing:
			prepare(missing[0])
			return {}
		ready = true
	var result := sheets.tiles(wanted,margin)
	return result if not broken() else {}

# Lần đầu: từng ô một ở luồng nền, nên mỗi khung nhiều nhất một ô lên GPU.
func prepare(id:int):
	if preparing:
		return
	preparing = true
	var mine := turn
	var done := await sheets.prepare_tile(id,true)
	if mine==turn:
		preparing = false
		if not done:
			fallback(map,"tile %d"%id)

func broken() -> bool:
	if not sheets.map_tiles.failed:
		return false
	fallback(map,"tile %d"%sheets.map_tiles.failed)
	return true

func close() -> void:
	turn += 1
	sheets.clear_tiles()
	if opened:
		sheets.terrain.close()
	opened = false
	numbers = []
	map = 0
	ready = false
	preparing = false
