extends "test_map_actions.gd"
# Danh sách nơi của chuỗi tân thủ (KiemTheMobile#517): tên thay tên bản đồ, tải trước gói; và nút ngựa nằm dưới mọi cửa sổ.
const WireFrame = preload("res://tests/social_wire.gd")
const Data = preload("res://libs/gamedata/src/module.gd").Dojo

# Chỗ tải giả: đếm gói, dừng ở gói có tên trong hold.
class Store extends "res://src/infra/content/updater.gd":
	signal release
	var files := []
	var asked := []
	var broken := []
	var hold := ""
	func fetch(url:String,_limit:int,_destination:="",_progress:Dictionary={}) -> Array:
		asked.append(url)
		await get_tree().process_frame
		if url=="regions/music.json":
			return [JSON.stringify({"8":part("c8")}).to_utf8_buffer()]
		var id := int(url.get_file().get_basename())
		return [JSON.stringify({"map":id,"side":128,"bounds":[1,1,3,4],"grid":part("a%d"%id),"images":part("b%d"%id)}).to_utf8_buffer()]
	static func part(name:String) -> Dictionary:
		var digest := name.sha256_text()
		return {"size":16,"url":"regions/"+digest+".zip","sha256":digest}
	func ensure_file(item:Dictionary,progress:Dictionary={}) -> bool:
		for name in ["a7","b7","a8","b8","c8","a9","b9"]:
			if part(name).sha256==item.sha256:
				files.append(name+("" if progress.get("optional",false) else "!"))
				if hold==name:
					hold = ""
					await release
				return name not in broken
		return false

var scene
var driver
var services
var store := Store.new()

func settle(frames:=12):
	for i in frames:
		await process_frame
		scene.take_frame()

func feed(row:={}):
	driver.ingest(WireFrame.frame(Data.COMMAND,Codec.encode("dojo",{1:1,2:0,3:0,4:"",5:"",6:0,7:0,8:0,9:0,10:0,11:0,12:"",13:"",14:0,15:"",16:[],17:[]}.merged(row,true))))
	scene.take_frame()

func verify():
	scene = Scene.new()
	root.add_child(scene)
	driver = scene.link.driver
	driver.set_process(false)                                # không có kết nối thật
	driver.character = Codec.decode("role_data",Codec.encode("role_data",{1:7,2:"Thử",4:0,5:5,16:10,17:10}))
	services = scene.infra.services
	var maps := {}
	for id in [1,7,8,9]:
		maps[str(id)] = {"Name":"Cũ %d"%id,"Width":640,"Height":640,"ShowMiniMap":true,"HorizontalCount":1,"VerticalCount":1}
	var packs = services.library.packs
	packs.assets = {"tables":{"maps":maps,"titles":{},"rules":{},"atlas":{},"colonies":{},"cross":{}},"items":{}}
	var tables:Dictionary = services.take_assets().tables
	scene.field.tables = tables
	scene.ui.state.tables = tables
	scene.field.map_id = 7
	maps["7"].ShowMiniMap = false                            # như mê cung, bản đồ thôn bị cướp đang mượn
	check_names(tables)
	await check_ahead(packs)
	check_mount()
	root.remove_child(scene)
	scene.free()
	print("PASS tên nơi, tải trước và nút ngựa")
	quit()

func check_names(tables:Dictionary):
	var maps:Dictionary = tables.maps
	services.loaded_map = 7
	services.stocked = {8:true,9:true}                       # phần này chưa tải gì
	feed({17:[{1:7,2:"Mộc Nhân Trang"},{1:8,2:"Trúc Lâm"},{1:99,2:"Không có"}]})
	assert(scene.field.local_map().name=="Mộc Nhân Trang" and maps["8"].Name=="Trúc Lâm" and maps["9"].Name=="Cũ 9" and not maps.has("99"))
	assert(maps["7"].Width==640 and maps["7"].ShowMiniMap,"chỉ thay tên và bật bản đồ nhỏ")
	# Gói sau không kèm danh sách thì giữ.
	feed({6:1})
	assert(maps["8"].Name=="Trúc Lâm" and driver.dojo.places==[[7,"Mộc Nhân Trang"],[8,"Trúc Lâm"],[99,"Không có"]])
	# Bảng Trọng Thương.
	scene.view.revival.sync_health(false,scene.ui.state.tables.maps,7,Vector2(100,100))
	assert("Mộc Nhân Trang" in scene.view.revival.notice.text)
	scene.view.revival.update_prompt({"close":true})
	# Màn chờ: tên nằm trong tiến độ, và tìm ngược ra mã bản đồ.
	scene.ui.screen().phases.observe_map({"name":"Trúc Lâm"})
	assert(scene.ui.state.map_id==8 and scene.ui.screen().phases.map_name=="Trúc Lâm")
	# Server đổi danh sách, rồi bái sư xong.
	feed({17:[{1:8,2:"Rừng Trúc"}]})
	assert(maps["7"].Name=="Cũ 7" and maps["8"].Name=="Rừng Trúc")
	feed({1:0,14:100})
	assert(maps["7"].Name=="Cũ 7" and maps["8"].Name=="Cũ 8" and not maps["7"].ShowMiniMap,"ra khỏi chuỗi thì về như cũ")
	feed({1:2})
	assert(maps["8"].Name=="Rừng Trúc")
	# Bái sư xong mà chưa rời bản đồ của chuỗi.
	services.loaded_map = 8
	feed({1:0,14:100})
	assert(maps["8"].Name=="Rừng Trúc","còn đứng đó thì giữ tên")
	services.loaded_map = 7
	scene.take_frame()
	assert(maps["8"].Name=="Cũ 8","sang bản đồ khác thì trả tên cũ")
	feed({1:2})
	driver.dojo = null
	scene.take_frame()
	assert(maps["8"].Name=="Cũ 8","nhân vật khác không có chuỗi")
	print("PASS tên nơi")

func check_ahead(packs:Node):
	services.library.remove_child(packs)
	packs.queue_free()
	services.library.packs = store
	services.library.add_child(store)
	store.active = {"version":"1"}
	store.settings = {"origin":""}
	services.stocked = {}
	# Từng bản đồ một, kèm nhạc. Bản đồ đang đứng thì bỏ qua, gói hỏng thì sang bản đồ sau và không hỏi lại.
	store.broken = ["a9"]
	feed({17:[{1:7,2:"A"},{1:9,2:"B"},{1:8,2:"C"}]})
	assert(services.ahead and store.files.is_empty(),"không tải ngay trong khung nhận gói")
	assert(not store.busy and not services.library.busy(),"lượt tải trước không chặn tải thường")
	await settle()
	assert(store.files==["a9","a8","b8","c8"],str(store.files))
	assert(not services.ahead and services.stocked=={9:true,8:true} and not services.library.failed_pack() and not services.loading)
	assert(services.loaded_map==7 and not store.region_layers and store.music_clip==null,"không mở bản đồ, không giữ nhạc")
	# Chuyển đúng bản đồ đang tải dở: dùng chung gói, không tải hai lần.
	services.stocked = {9:true}
	store.broken = []
	store.files = []
	store.hold = "a8"
	await settle(4)
	assert(store.files==["a8"])
	driver.map_id = 8
	scene.link.phase = "loading_region"
	services.load_pending()
	assert(services.ahead.stop)
	for i in 6:
		await process_frame
	assert(store.files==["a8"] and services.loading.name=="C","chờ chung gói đang tải, màn chờ hiện tên mới")
	store.release.emit()
	for i in 30:
		await process_frame
	assert(store.files.count("a8")+store.files.count("a8!")==1 and store.files.count("b8!")==1 and not store.files.has("b8") and not services.ahead,str(store.files))
	assert(not services.stocked.has(8),"bỏ dở thì chưa tính là xong")
	# Lượt tải trước hỏng thì người đang chờ tự tải, không nhận lỗi.
	store.files = []
	store.hold = "b9"
	store.broken = ["b9"]
	store.ensure(Store.part("b9"),{"ahead":true,"optional":true})
	var waiting := {}
	var result := []
	take(waiting,result)
	await process_frame
	store.broken = []
	store.files.append("-")
	store.broken = ["b9"]
	store.release.emit()
	store.broken = []
	for i in 4:
		await process_frame
	assert(result==[true] and store.files==["b9","-","b9!"],str([result,store.files]))
	print("PASS tải trước")

func take(progress:Dictionary,result:Array):
	result.append(await store.ensure(Store.part("b9"),progress))

func check_mount():
	var view = scene.view
	var layers = view.layers
	assert(layers.main.is_ancestor_of(view.mount) and not layers.on_top.is_ancestor_of(view.mount),"nút ngựa thuộc vòng kỹ năng")
	view.mount.show()
	view.revival.show()
	layers.arrange()
	assert(layers.dynamic.is_ancestor_of(view.revival) and layers.main.get_index()==0,"cửa sổ nằm trên màn chính")
	# Chạm vào chỗ nút ngựa lúc bảng Trọng Thương mở thì không tới nút.
	view.revival.layout(Vector2(1280,720))
	assert(layers.topmost(layers,view.mount.get_global_rect().get_center())!=view.mount)
	view.revival.hide()
	print("PASS nút ngựa")
