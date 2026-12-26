# Gói nội dung: ảnh theo màn, dữ liệu map, ô nền và phiếu tải.
extends "contract/content.gd"

var services
var frame:Data.Frame
# Việc BONUS_MAP đang chạy và bảng đếm byte của nó.
var bonus:Job
var counted := {}
# Đổi khi trả ảnh bản đồ thế giới, để lần tải dở không giữ lại ảnh.
var world_turn := 0

func _init(source,shared:Data.Frame):
	services = source
	frame = shared

func start(origin:String,app_version:int) -> void:
	services.start_update({"origin":origin,"app_version":app_version})

func answer(accepted:bool) -> bool:
	return services.library.answer(accepted)

func take_assets() -> Data.Assets:
	var assets := Data.Assets.new()
	if services.library.peek().is_empty():
		push_error("infra: take_assets() khi nội dung chưa sẵn sàng hoặc đã lấy")
		return assets
	var data:Dictionary = services.take_assets()
	assets.version = services.library.status().version
	assets.textures = data.textures
	# Ảnh nền màn cấu hình đã ở Frame.update; cảnh và ui không giữ thêm.
	assets.textures.erase("config_back")
	assets.clips = data.clips
	assets.icons = data.icons
	assets.items = data.items
	assets.spells = data.spells
	assets.effects = data.effects
	assets.symbols = data.symbols
	assets.upgrades = data.upgrades
	assets.journal = data.journal
	assets.tables = data.tables
	assets.visuals = data.visuals
	assets.travel = data.travel
	assets.drop_pivots = data.get("drop_pivots",{})
	return assets

func art(kind:Art,app_version:=0) -> Dictionary:
	match kind:
		Art.FIRST:
			return services.library.first_screen(app_version) if app_version>0 else {}
		Art.CONFIG:
			return config_art()
		Art.LOGIN:
			return services.library.login_art()
		Art.ROSTER_WAIT:
			return services.library.roster_art(false)
		Art.ROSTER:
			return services.library.roster_art(true)
		Art.WELCOME:
			return services.library.welcome_art()
	return {}

# Thanh tiến độ của màn cấu hình, nằm trong tài nguyên vừa tải nên có trước take_assets().
func config_art() -> Dictionary:
	var textures:Dictionary = services.library.peek().get("textures",{})
	var images := {}
	for key in ["map_track","map_fill","map_handle"]:
		if textures.has(key):
			images[key] = textures[key]
	return images

func release_art(kind:Art) -> void:
	if kind in [Art.ROSTER,Art.ROSTER_WAIT]:
		services.library.release_roster()

func take_region() -> Dictionary:
	return services.take_region()

func plan_entrance(plan:Dictionary) -> void:
	services.queue_tiles(plan)

func tiles(want:Tiles) -> Dictionary:
	return services.world_tiles(want.map_id,want.ids,frame.phase,want.slots,want.margin)

func load_job(job:Job) -> Dictionary:
	var request := job.request
	match job.kind:
		Job.Kind.ACTOR:
			return await services.library.unit_clip(request.resource,request.direction,request.motion)
		Job.Kind.LAYERS:
			return await services.library.layers(request)
		Job.Kind.SPELL:
			return await services.spell_clip(request)
		Job.Kind.PREVIEW:
			var image:Texture2D = await services.preview(request.id)
			return {"image":image} if image else {}
		Job.Kind.WORLD_ART:
			# Lần hỏi sau thay lần hỏi trước còn đang chờ.
			world_turn += 1
			var turn := world_turn
			var pack:Dictionary = await services.library.world_pack()
			return services.library.world_art(pack) if turn==world_turn else {}
		Job.Kind.OUTFIT:
			return await services.library.outfit()
		Job.Kind.BONUS_LIST:
			return await services.library.bonus_listing(request.maps)
		Job.Kind.BONUS_MAP:
			return await load_bonus(job)
		Job.Kind.ROLLS:
			return services.gateway.item_rolls(request.rows)
	return {}

func load_bonus(job:Job) -> Dictionary:
	var progress := {}
	bonus = job
	counted = progress
	var outcome:String = await services.library.bonus_download(job.request.id,progress)
	# Đã thôi hoặc có việc mới hơn thì bỏ kết quả cũ.
	if bonus!=job:
		return {}
	bonus = null
	counted = {}
	return {"outcome":outcome}

# Mỗi khung hình: đổi số byte đã nhận thành phần trăm trên phiếu.
func measure_bonus():
	if not bonus or counted.get("total",0)<=0:
		return
	var received:int = counted.get("done",0)+counted.get("waiting_bytes",0)
	if counted.has("request"):
		received += counted.request.get_downloaded_bytes()
	received += counted.get("verifying_bytes",0)
	bonus.percent = int(100.0*received/counted.total)
	bonus.verifying = counted.has("verifying_bytes") and received==counted.total

func cancel_bonus() -> void:
	bonus = null
	counted = {}
	services.library.cancel_bonus()

func release_world() -> void:
	world_turn += 1
	services.library.release_world()

func failed_pack() -> int:
	return services.library.failed_pack() if frame.phase=="playing" else 0

func retry_pack(serial:int) -> void:
	services.library.retry_pack(serial)

func take_version_warning() -> String:
	return services.gateway.take_version_warning()
