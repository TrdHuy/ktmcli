extends SceneTree

# So module ui với app/main.gd trên cùng dữ liệu (#160, đợt 3a). Mỗi khung hình chạy main.gd thật, ghi lại những gì nó
# đưa vào view.gd, rồi đưa đúng những thứ đó cho module qua ba cửa. Hai cây nút phải giống nhau: bảng đang mở, chữ, ảnh,
# vị trí, trạng thái. Cùng một lần bấm phải ra cùng thao tác, theo cùng thứ tự.
#
# Phần so sánh cần gói nội dung out/http/v2; máy không có gói thì chỉ chạy phần không cần.
# KTM_UI_SHOTS=<folder> lưu ảnh từng bảng của hai bên, cần chạy có màn hình.
const Ui = preload("res://src/ui/module.gd")
const Data = preload("res://libs/gamedata/src/module.gd")
const Loader = preload("res://src/infra/content/asset_loader.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const Frames = preload("res://tests/social_wire.gd")
const Direct = preload("res://src/infra/network/direct.gd")
const Actors = preload("res://src/game/presentation.gd")
const Hit = Ui.Hit.Where
const ME := 200108
const ITEM := 100
const SWORD := 3748
const STEP := 0.047
const VIEW := Vector2(1280,720)

# Phiên mạng thật, không có socket.
class OldDriver extends "../out/truoc-module/src/infra/network/driver/session.gd":
	func _process(_delta):
		pass
	func write_frame(_packet:PackedByteArray) -> Error:
		return OK

# infra của main.gd: tin do test đưa vào, không tải gì.
class Feed extends "../out/truoc-module/src/infra/services.gd":
	# Báo sau mỗi khung: gói đang tải tiến thêm một bước.
	signal loaded
	var data := {}
	var region := {}
	var image:Texture2D
	func _init():
		connection.driver.free()
		connection.driver = OldDriver.new()
		perf = connection.driver.perf
	func _ready():
		pass
	func _process(_delta):
		pass
	func session(_watch:=0) -> Dictionary:
		return data
	func perform(_op:String,_order:Dictionary):
		pass
	func take_region() -> Dictionary:
		var result := region
		region = {}
		return result
	func queue_tiles(_plan:Dictionary):
		pass
	func world_tiles(_id,_ids,_phase,_slots=[],_margin=[]) -> Dictionary:
		return {}
	func layers(_request:Dictionary) -> Dictionary:
		return {}
	func actor_clip(_resource,_direction,_motion) -> Dictionary:
		return {}
	func spell_clip(_job:Dictionary) -> Dictionary:
		return {}
	func preview(_id:int) -> Texture2D:
		return image
	func world_pack() -> Dictionary:
		return {}
	func world_art(_pack) -> Dictionary:
		return {}
	func request_outfit() -> Dictionary:
		return {}
	func bonus_listing(_maps) -> Dictionary:
		return {"missing":[{"id":6,"size":900,"name":"6.zip"},{"id":35,"size":800,"name":"35.zip"}]}
	func download_bonus_map(_id,progress:Dictionary) -> String:
		progress.merge({"total":100,"done":40})
		await loaded
		await loaded
		return "ok"
	func item_rolls(_rows:Array) -> Dictionary:
		return {}
	func roster_art(_animation:=true) -> Dictionary:
		return {}
	func release_roster():
		pass
	func stats() -> Dictionary:
		return {"actors":0,"window":0}
	func margin(_width:float) -> float:
		return 0.0
	func audio(_state,_muted):
		pass
	func background(_delta,_level,_phase):
		pass
	func play_click(_level):
		pass
	func voice_session(_active):
		pass
	func take_version_warning() -> String:
		return ""

# Ghi các lời gọi main.gd tới ui. Lời gọi ui tự gọi bên trong thì không ghi.
class Tape:
	var armed := false
	var depth := 0
	var rows := []
	func enter(key:String,values:Array):
		if key.begins_with("hotkeys.") and values[0].get("slots",[]).size()==6:    # bản cũ chưa có ba ô thêm (KiemTheMobile#509)
			for i in 3:
				values[0].slots.insert(5,{})
		if armed and depth==0:
			rows.append([key,values.map(Tape.copy)])
		depth += 1
	func leave():
		depth -= 1
	static func copy(value):
		return value.duplicate(true) if value is Dictionary or value is Array else value

	# Lớp con của một file ui: ghi lại các hàm trong danh sách rồi chạy như cũ.
	static func recorder(path:String,key:String,names:Array,tape):
		var base := load(path) as Script
		var source := "extends \"%s\"\nvar tape\n"%path
		var methods := {}
		for method in base.get_script_method_list():
			methods[method.name] = method
		for name in names:
			assert(methods.has(name),path+" "+name)
			var method:Dictionary = methods[name]
			var total:int = method.args.size()
			var fixed:int = total-method.default_args.size()
			var words := range(total).map(func(i): return "a%d"%i)
			var head := range(total).map(func(i): return "a%d:Variant"%i+("" if i<fixed else "=&\"~none\""))
			var kind:String = type_string(method.return.type) if method.return.type!=TYPE_NIL else ""
			source += "func %s(%s)%s:\n"%[name,",".join(head)," -> "+kind if kind else ""]
			source += "\tvar given := [%s].filter(func(v): return not (v is StringName and v==&\"~none\"))\n"%",".join(words)
			source += "\ttape.enter(\"%s.%s\",given+%s.slice(given.size()-%d))\n"%[key,name,var_to_str(method.default_args),fixed]
			if kind:
				source += "\tvar result\n"
			for count in range(fixed,total+1):
				source += "\tif given.size()==%d:\n\t\t%ssuper.%s(%s)\n"%[count,"result = " if kind else "",name,",".join(words.slice(0,count))]
			source += "\ttape.leave()\n"
			if kind:
				source += "\treturn result\n"
		var script := GDScript.new()
		script.source_code = source
		assert(script.reload()==OK,source)
		var result = script.new()
		result.tape = tape
		return result

# File ui -> hàm main.gd gọi với dữ liệu của game. drain và sync_admin chỉ để bỏ qua các lời gọi bên trong.
const CALLS := {
	"gains": ["enqueue"], "rewards": ["push"], "item_details": ["display"], "warehouse": ["display"],
	"submission": ["display"], "shop": ["display","refresh","set_inventory"], "tokens": ["open","refresh"],
	"stalls": ["display","set_inventory"], "trade": ["display","set_inventory"],
	"level_up": ["display"], "enhance": ["display"], "signet": ["display"], "crystals": ["display"],
	"crafting": ["refresh","display_components","update_status"], "profile": ["populate","receive"],
	"inspection": ["display"], "skill_tree": ["display","ask"], "hotkeys": ["open","refresh"],
	"auto_panel": ["open","refresh"], "settings": ["open"], "bottom": ["set_locked"],
	"book": ["show_list","show_detail","refresh_status"], "agenda": ["show_day"], "mail": ["receive"],
	"nearby": ["display"], "quick_items": ["display"], "team": ["receive"], "guild": ["receive"],
	"local_map": ["present","receive","show_world"], "shells": ["display"], "draw_panel": ["display"],
	"rounds": ["display"], "prayer": ["display","point","lock"], "resource_bonus": ["receive","progress","finish"],
	"message_box": ["present"], "client_dialog": ["present"],
}
const FILES := {"level_up":"equip_level_up","bottom":"bottom_bar","book":"quest_book","draw_panel":"prize_draw","message_box":"prompt_stack"}
# Bảng game tự đóng bằng View "close".
const CLOSED_BY_GAME := ["item","skills","local_map","bonus","level_up","enhance","signet","crystals","submission","crafting"]

# Nhận trạng thái main.gd báo cho trang web.
class Probe:
	var extra := {}
	var ids := []
	func due(_interactive,_delta) -> bool:
		return false
	func publish(_name,screens,_online,_hero,_phase,_character):
		ids = screens

class Old extends "../out/truoc-module/main.gd":
	# Ui của bản cũ, theo đường dẫn tuyệt đối như các file trong folder đó gọi nhau.
	static var OLD_UI := ProjectSettings.globalize_path("res://").path_join("../out/truoc-module/src/ui").simplify_path()
	var tape := Tape.new()
	var assets := {}
	var drained := []
	var state := {}
	var quick := {}
	var probe := Probe.new()
	func _init():
		infra.free()
		infra = Feed.new()
		ui.free()
		ui = Tape.recorder(OLD_UI+"/view.gd","view",["notice","wallet","open_bag","show_dialog","outfit_status","draw_state",
			"show_session","drain","sync_admin"],tape)
		for key in CALLS:
			ui.get(key).free()
			ui.set(key,Tape.recorder("%s/%s.gd"%[OLD_UI,FILES.get(key,key)],key,CALLS[key],tape))
		ui.profile.gear.free()
		ui.profile.gear = Tape.recorder(OLD_UI+"/profile_gear.gd","gear",["display_own"],tape)
		ui.chat.preview.free()
		ui.chat.preview = Tape.recorder(OLD_UI+"/mini_chat.gd","preview",["quest_path"],tape)
	func _ready():
		add_child(infra)
		add_child(post)
		post.world.add_child(game)
		add_child(ui)
		game.open(assets)
		ui.open(assets.textures.duplicate(),assets.visuals.get("panels",{}))
		ui.startup.release()
		started = true
	func _process(_delta):
		pass
	func handle(intent:Dictionary):
		drained.append(intent.duplicate(true))
		super(intent)
	func tick(delta:float):
		tape.armed = true
		web_probe = probe
		super._process(delta)
		infra.loaded.emit()
		tape.armed = false
	func touch(event:InputEvent):
		tape.armed = true
		_input(event)
		_unhandled_input(event)
		tape.armed = false

var problems := []
var old:Old
var ui:Ui.Ui
var view
var frame := Data.Frame.new()
var parts := {}
var session := {}
var label := ""
var shots := OS.get_environment("KTM_UI_SHOTS")
var opened_once := {}
var ops_seen := {}
var last_choices := {}

func _initialize():
	start.call_deferred()

# Cùng một chỗ sai ở nhiều cảnh chỉ báo một lần.
var reported := {}

func fail(text:String):
	var where := text.get_slice(":",0)
	if problems.size()<40 and not reported.has(where):
		reported[where] = true
		problems.append("%s: %s"%[label,text])

func check(ok:bool,text:String):
	if not ok:
		fail(text)

# Phần cần gói nội dung

func fields(value:Object) -> Array:
	return value.get_property_list().filter(func(p): return p.usage&PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return p.name)

# Bảng session() của phiên, cộng tin của bước này.
func feed(extra:Dictionary):
	var data:Dictionary = old.infra.connection.snapshot()
	data.merge({"rate":60.0,"charge":80})
	data.merge(session.duplicate(true),true)
	data.merge(extra.duplicate(true),true)
	old.infra.data = data
	frame = Data.Frame.new()
	for key in parts:
		if data.has(key) and not (data[key]==null and frame.get(parts[key]).get(key)!=null):
			frame.get(parts[key]).set(key,Tape.copy(data[key]) if parts[key]!="world" else data[key])
	frame.phase = data.phase
	frame.update.phase = "ready"
	if data.has("spectator"):
		frame.watch.active = true
		for key in fields(frame.watch):
			if data.spectator.has(key):
				frame.watch.set(key,data.spectator[key])

# Lời gọi của main.gd -> [bảng, data] mà game gửi qua contract. Câu báo ui tự nói thì bỏ.
func to_views(rows:Array) -> Array:
	var own := [frame.events.tip,frame.events.portal_error,frame.replies.team.get("tip","")]
	var out := []
	for i in rows.size():
		var key:String = rows[i][0]
		var a:Array = rows[i][1]
		var panel := key.get_slice(".",0)
		match key:
			"view.notice":
				if a[0] and not a[0] in own and not a[0] in local_notices:
					out.append(["notice",{"text":a[0]}])
			"view.wallet": out.append(["wallet",{"labels":a[0]}])
			"view.open_bag": out.append(["bag",{"cells":a[0]}])
			"view.show_dialog": out.append(["dialogue",{"state":a[0]}])
			"view.outfit_status": out.append(["outfit",{"text":a[0],"loading":a[1]}])
			"gains.enqueue": out.append(["gain",{"row":a[0]}])
			"rewards.push": out.append(["reward",{"item":a[0]}])
			"item_details.display": out.append(["item",{"card":a[0]}])
			"warehouse.display": out.append(["warehouse",{"state":a[0]}])
			"submission.display": out.append(["submission",{"state":a[0],"fresh":a[1],"gift":a[0].is_empty()}])
			"shop.display": out.append(["shop",{"state":a[0]}])
			"shop.refresh": out.append(["shop",{"state":{"open":false,"offers":old.ui.shop.offers.duplicate(true)}}])
			"shop.set_inventory": out.append(["shop_stock",{"cells":a[0]}])
			"tokens.open": out.append(["tokens",{"catalog":a[0]}])
			"tokens.refresh": out.append(["tokens",{"catalog":old.ui.tokens.catalog.duplicate(true)}])
			"stalls.display": out.append(["stall",{"state":a[0],"limit":a[2]}])
			"stalls.set_inventory": out.append(["stall_stock",{"rows":a[0]}])
			"trade.display": out.append(["trade",{"state":a[0]}])
			"trade.set_inventory": out.append(["trade_stock",{"cells":a[0]}])
			"level_up.display","enhance.display","signet.display":
				if a[0].get("close",false):
					out.append(["close",{"panel":panel}])
				elif a[0].has("view"):
					out.append([panel,{"result":a[0],"cells":a[3]}])
			"crystals.display": out.append(["crystals",{"state":a[0],"opening":a[2]}])
			"crafting.refresh": out.append(["crafting",{"choices":a[0].merged({"category":-1,"kind":-1,"level":-1,"chosen":-1,"reason":""}),"depth":a[1]}])
			"crafting.display_components": out.append(["crafting_parts",{"parts":a[0]}])
			"crafting.update_status": out.append(["crafting_status",{"status":a[0].merged({"unit":"","points":0,"able":a[0].ready,"hint":"","finished":false,"refused":false})}])
			"profile.receive":
				if a[0].has(1) and (a[0][2] or old.ui.profile.panel.visible):
					out.append(["profile",{"attributes":a[0][1]}])
			"profile.populate":
				if frame.watch.active and frame.watch.attributes.is_empty():
					out.append(["profile",{"attributes":{}}])
			"gear.display_own": out.append(["profile_gear",{"card":a[0],"state":a[2]}])
			"inspection.display": out.append(["inspection",{"card":a[0]}])
			"skill_tree.display": out.append(["skills",{"state":a[0],"index":a[1],"restore":a[2]}])
			"skill_tree.ask": out.append(["skills_confirm",{"intent":a[0],"group":a[2]}])
			"hotkeys.open": out.append(["hotkeys",{"bindings":a[0],"changed":-2}])
			"hotkeys.refresh": out.append(["hotkeys",{"bindings":a[0],"changed":a[1]}])
			"auto_panel.open": out.append(["auto_panel",{"options":a[0],"choices":a[1]}])
			"auto_panel.refresh": out.append(["auto_panel",{"options":old.auto_options,"choices":old.ui.auto_panel.choices.duplicate(true)}])
			"settings.open": out.append(["settings",{"values":a[0]}])
			"bottom.set_locked": out.append(["lock_move",{"locked":a[0]}])
			"book.show_list": out.append(["book",{"rows":a[0],"side":a[1]}])
			"book.show_detail": out.append(["book_detail",{"row":a[0]}])
			"book.refresh_status": out.append(["book_status",{"completed":a[0]}])
			"agenda.show_day": out.append(["agenda",{"day":a[0]}])
			"mail.receive": out.append(["mail",{"state":a[0]}])
			"nearby.display": out.append(["nearby",{"people":a[0]}])
			"team.receive": out.append(["team",{"state":a[0],"cards":a[5]}])
			"guild.receive": out.append(["guild",{"state":a[0]}])
			"local_map.present": out.append(["local_map",{"state":a[0]}])
			"local_map.receive": out.append(["map_image",{"token":old.ui.local_map.map_id,"image":a[1]}])
			"local_map.show_world": out.append(["world_map",{"token":a[0],"atlas":a[1],"art":a[2]}])
			"preview.quest_path": out.append(["quest_path",{"route":a[0]}])
			"shells.display": out.append(["shells",{"state":a[0],"opening":a[1]}])
			"draw_panel.display": out.append(["draw",{"state":a[0],"opening":a[1]}])
			"rounds.display": out.append(["rounds",{"state":a[0],"gear":a[4],"guide":a[5]}])
			"prayer.display":
				# main.gd gọi point() ngay sau display().
				out.append(["prayer",{"state":a[0],"result":a[1],"angle":rows[i+1][1][0],"selected":rows[i+1][1][1]}])
			"prayer.lock": out.append(["prayer_spin",{"angle":old.prayer.angle(),"selected":old.prayer.selected}])
			"prayer.point":
				if rows[i-1][0]!="prayer.display":
					out.append(["prayer_spin",{"angle":a[0],"selected":a[1]}])
			"resource_bonus.receive": out.append(["bonus",{"award":a[0],"missing":a[1],"gear":a[5]}])
			"resource_bonus.progress": out.append(["bonus_progress",{"token":a[0],"percent":a[1],"verifying":a[2]}])
			"resource_bonus.finish": out.append(["bonus_result",{"token":a[0],"outcome":a[1]}])
			"message_box.present":
				# Câu hỏi của server ui đọc thẳng từ Frame.
				if frame.events.prompt.is_empty():
					out.append(["confirm",{"prompt":a[0]}])
	return out

func send_view(panel:String,data:Dictionary):
	var next := Ui.PanelView.new()
	next.panel = panel
	next.data = data
	check(data.has_all(Ui.PanelView.PANELS[panel]),"bảng %s thiếu trường %s"%[panel,data.keys()])
	ui.panels().show(next)
	opened_once[panel] = true

func scene() -> Ui.Scene:
	var field = old.game
	var crowd = field.sprites.crowd
	var result := Ui.Scene.new()
	result.state = old.state
	result.generation = crowd.generation
	result.actors = field.sprites.onscreen
	result.clips = crowd.clips
	result.vendors = field.vendors
	result.own_stall = field.own_stall
	result.quick_items = old.quick
	result.map_tiles = field.terrain.tiles
	result.map_positions = field.terrain.positions
	result.path = field.motion.path
	if field.online and field.region().get("ShowMiniMap",false):
		result.map_point = field.state.get("map_point")
	result.target_role = field.relations.target
	if frame.phase=="playing" and not field.frozen and not field.relations.target:
		result.target_monster = maxi(0,field.casting.selected)
	result.talk_target = old.npc_shortcut.target
	result.can_act = field.alive and field.conditions.action_allowed()
	result.finding_path = frame.phase=="playing" and field.finding_path()
	result.fighting = frame.phase=="playing" and field.combat_indicator()!=0
	result.entering = frame.phase=="playing" and old.map_entry.started>=0
	result.role_rows = preload("res://src/game/role_headers.gd").project(old.state,old.infra.data,field.tables.titles,false,field.tables.offices,field.tables.mantles)
	result.radar = preload("res://src/game/radar.gd").project(old.state,old.infra.data,crowd.portals.active,field.region().get("ShowMiniMap",false),false)
	return result

# Thao tác chỉ đổi giao diện, main.gd xử lý bằng cách gọi lại ui.
const LOCAL := ["level_up_item","enhance_item","signet_item","top_function","bag_action","whisper","open_admin","token_remove","token_notice","voice_notice","chat_warning"]
var local_notices := []

func outgoing(intent:Dictionary) -> bool:
	if intent.op in LOCAL or intent.has("review") or intent.get("action")is String and intent.op=="people" and intent.action=="browse":
		return false
	return not (intent.op=="answer" and intent.has("dialog_revision")) and not (intent.op in ["trade","stall"] and intent.has("warning"))

# Khóa &"a" và "a" như nhau.
static func keyed(rows:Array) -> String:
	return str(rows).replace("&\"","\"")

# Một khung hình của hai bên. acts: việc làm trên màn hình, chạy với từng view.
func step(extra:={},acts:=[]):
	for act in acts:
		act.call(old.ui)
		act.call(view)
	feed(extra)
	var forge := []
	for panel in ["level_up","enhance","signet"]:
		for event in old.ui.get(panel).events:
			var data:Dictionary = event.duplicate(true)
			data.erase("op")
			forge.append([panel+"_item",data])
	for event in old.ui.quick_items.events:
		forge.append(["quick_item",event.duplicate(true)])
	if old.ui.stall_labels.selected:
		forge.append(["visit_stall",{"id":old.ui.stall_labels.selected}])
	if old.ui.npc_talk.requested:
		forge.append(["talk_npc",{"npc":old.ui.npc_talk.requested}])
	var draft:String = old.ui.chat.draft.text
	# main.gd xử lý thao tác bằng trạng thái của khung trước.
	old.drained = []
	old.tick(STEP)
	var expected := []
	for intent in old.drained:
		if outgoing(intent):
			var data:Dictionary = intent.duplicate(true)
			data.erase("op")
			if intent.op=="share_location":
				data.merge({"draft":draft,"limit":old.ui.chat.draft.max_length})
			if frame.watch.active and intent.op=="inspect_item":
				data.actions = []
				data.erase("shop")
			expected.append([intent.op,data])
	expected.append_array(forge)
	var rows:Array = old.tape.rows
	old.tape.rows = []
	for row in rows:
		if row[0]=="view.draw_state":
			old.state = row[1][0]
		elif row[0]=="quick_items.display":
			old.quick = row[1][0]
	ui.screen().update(STEP,frame)
	var given := []
	for intent in ui.actions().drain():
		check(Ui.Intent.OPS.has(intent.op) and intent.data.has_all(Ui.Intent.OPS[intent.op]),"thao tác %s thiếu trường: %s"%[intent.op,intent.data.keys()])
		ops_seen[intent.op] = true
		if not intent.op in ["preview_pose","open_map"]:
			given.append([intent.op,intent.data])
	if keyed(given)!=keyed(expected):
		fail("thao tác khác:\n  main   %s\n  module %s"%[expected,given])
	for row in rows:
		if row[0]=="client_dialog.present":
			var dialog := Ui.Dialog.new()
			dialog.key = "test"
			dialog.close = row[1][0].is_empty()
			for key in ["title","content","ok","cancel"]:
				if row[1][0].has(key):
					dialog.set(key,row[1][0][key])
			ui.panels().dialog(dialog)
	if expected.any(func(row): return row[0]=="share_location") and old.ui.chat.draft.text!=draft:
		send_view("chat_place",{"text":old.ui.chat.draft.text.trim_prefix(draft)})
	for row in to_views(rows):
		if row[0]=="crafting":
			last_choices = row[1].choices
		send_view(row[0],row[1])
	var open:Dictionary = ui.actions().surface().panels
	var other := panels_of(old.ui)
	for panel in CLOSED_BY_GAME:
		if open.has(panel) and not other[panel].visible:
			send_view("close",{"panel":panel})
	ui.screen().draw(scene())
	ui.screen().layout(root.get_visible_rect().size,0.0)
	await process_frame

# Bảng của view cũ, tìm bằng cùng danh sách của module.
func panels_of(tree) -> Dictionary:
	ui.state.view = tree
	var out:Dictionary = ui.state.collect_nodes()
	ui.state.view = view
	return out

# Biến chạy theo đồng hồ máy hoặc đếm số lần vẽ, và biến của khung ghi băng.
const NOISE := ["tape","age","elapsed","check_at","now","next","sale_start","last_ms","last_bytes_ms","serial","revision","poll","tick",
	"enemy_elapsed","remaining","last_update","updated","accumulator","time","until","due_at","last_move","last_received","batch_start","item","clock","clock_ms"]

static func plain(value):
	# prefab_view.gd tự tạo một điểm ảnh trắng cho mỗi bảng.
	if value is ImageTexture and value.get_size()==Vector2.ONE:
		return ["một điểm ảnh",value.get_image().get_pixel(0,0)]
	if value is AtlasTexture:
		return [value.atlas,value.region]
	if value is Vector2:
		return value.snapped(Vector2.ONE*0.01)
	if value is float:
		return snappedf(value,0.01)
	if value is Signal or value is Callable:
		return null
	if value is Object and not value is Resource:
		return value.get_class()
	return value

# Bản mới bọc form trong ui/account/entry.gd.
static func unwrap(node:Node) -> Node:
	var script:Script = node.get_script()
	return node.form if script and script.resource_path.get_file()=="entry.gd" else node

# Vùng ba cột tùy chọn của bảng Thiết Lập. Bản cũ cắt cột thứ ba và phải vuốt, bản mới xếp vừa khung (KiemTheMobile#257);
# test_settings_layout.gd đo phần này.
static func options_box(node:Node) -> bool:
	if not node is ScrollContainer:
		return false
	var script:Script = node.get_node("../..").get_script()
	while script and script.resource_path.get_file()!="settings.gd":
		script = script.get_base_script()
	return script!=null

func compare(a:Node,b:Node,where:String):
	# Thông báo đã gộp vào một bảng (KiemTheMobile#405), test_broadcast.gd và test_interface_kit.gd đo.
	# Thiết Lập Kỹ Năng đã xếp lại để có tên (KiemTheMobile#404), test_hand_skill.gd đo.
	if options_box(a) or b.get_script() and b.get_script().resource_path.get_file() in ["notifications.gd","hotkeys.gd"]:
		return
	if b==view.team.mini.scroll_body:                                # khung cắt theo dòng của danh sách nhiệm vụ (KiemTheMobile#374)
		b = view.team.mini.entries
	var shell := b
	b = unwrap(b)
	var names := []
	if a is CanvasItem:
		names.append_array(["visible","modulate","self_modulate"])
	if a is Control:
		names.append_array(["position","size","scale","tooltip_text","mouse_filter"])
	for key in ["text","disabled","button_pressed","icon","texture","texture_normal","value","max_value","editable","selected","item_count"]:
		if key in a:
			names.append(key)
	if a.get_script():
		for property in b.get_property_list():
			if property.usage&PROPERTY_USAGE_SCRIPT_VARIABLE and property.type in [TYPE_BOOL,TYPE_INT,TYPE_STRING,TYPE_VECTOR2,TYPE_COLOR] and not property.name in NOISE and property.name in a:   # biến client cũ chưa có thì không có gì để so
				names.append(property.name)
	# Đang xem bot thì bản mới làm mờ nút thay vì ẩn (KiemTheMobile#295), test_spectator.gd đo.
	if view.watch_dim.dimmed(b):
		return
	for key in names:
		# Bản mới ẩn hiện cái vỏ, form bên trong luôn hiện.
		var owner := shell if key=="visible" else b
		if str(plain(a.get(key)))!=str(plain(owner.get(key))):
			fail("%s.%s: main %s, module %s"%[where,key,plain(a.get(key)),plain(owner.get(key))])
	# Kỹ Năng Sống đã xếp lại và thêm phần hướng dẫn (KiemTheMobile#465), client/tests/crafting.gd đo. Ở đây chỉ so lúc mở, đóng.
	if b==view.crafting.panel:
		return
	# Thẻ chi tiết đã dựng lại (KiemTheMobile#447), test_item_card.gd và test_tooltip.gd đo chỗ đặt. Ở đây chỉ so các nút.
	if b==view.item_details:
		var labels := [a,b].map(func(panel): return panel.actions.get_children().map(func(node): return node.text) if panel.visible else [])
		if labels[0]!=labels[1]:
			fail("%s: nút của chi tiết món: main %s, module %s"%[where,labels[0],labels[1]])
		return
	var left := a.get_children(true).filter(func(n): return not n.is_queued_for_deletion() and not n is Popup)
	var right := b.get_children(true).filter(func(n): return not n.is_queued_for_deletion() and not n is Popup)
	# Bản cũ không có: đệm cuối danh sách nhiệm vụ (KiemTheMobile#374), nút thu gọn nhân vật (KiemTheMobile#429, test_hud_layout.gd đo), số bản (KiemTheMobile#313, test_build_name.gd đo), nút Nhãn mới (KiemTheMobile#335, test_name_plates.gd đo) và hai ô Rung, Giảm chuyển động (KiemTheMobile#416, test_settings_layout.gd đo).
	for extra in [view.build,view.settings.build,view.settings.plates,view.profile.fold,view.team.mini.tail,view.watch_bar]+view.settings.feels.values():
		right.erase(extra)
	# Chữ thưởng đã dời xuống dưới các cửa sổ (KiemTheMobile#371), test_panel_order.gd đo thứ tự.
	if old.ui.gains in left:
		compare(old.ui.gains,view.gains,where+"/gains")
	left.erase(old.ui.gains)
	right.erase(view.gains)
	# Món vừa nhận đã dời theo, bỏ khung nền và nhanh hơn bản cũ (KiemTheMobile#412), test_events_checks.gd và test_panel_order.gd đo.
	left.erase(old.ui.rewards)
	right.erase(view.rewards)
	if left.size()!=right.size():
		fail("%s: main %d nút con, module %d"%[where,left.size(),right.size()])
		return
	for i in left.size():
		var script:Script = right[i].get_script()
		compare(left[i],right[i],where+"/"+(script.resource_path.get_file().get_basename() if script else right[i].get_class())+"[%d]"%i)

# Chờ bảng xếp chỗ xong rồi so cả cây và Surface.
func settle(name:String,extra:={}):
	label = name
	for i in 3:
		await step(extra)
	compare(old.ui.layers,view.layers,"")
	var surface := ui.actions().surface()
	var other := panels_of(old.ui)
	for key in other:
		if other[key].visible!=surface.panels.has(key):
			fail("Surface.panels.%s khác"%key)
	old.observe_browser()
	check(str(ui.actions().screens())==str(old.probe.ids),"màn báo cho trang web: main %s, module %s"%[old.probe.ids,ui.actions().screens()])
	if ui.state.watching:
		var report:Dictionary = ui.actions().watch_report()
		report.erase("spectatorControl")
		check(report==old.probe.extra,"báo cáo khán giả: main %s, module %s"%[old.probe.extra,report])
	check(surface.skills_shown==old.ui.bottom.showing_skills() and surface.reserve_gear==old.ui.profile.gear.reserve.button_pressed,"Surface khác")
	if shots:
		await shoot(name)

# Chụp từng bên, đẩy bên kia ra ngoài màn hình. Ẩn đi thì bảng tự bỏ nội dung.
func shoot(name:String):
	for side in [["main",old.ui,view],["module",view,old.ui]]:
		side[1].offset = Vector2.ZERO
		side[2].offset = Vector2(VIEW.x*2,0)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s-%s.png"%[shots,name,side[0]])
	old.ui.offset = Vector2.ZERO

func close_all():
	for tree in [old.ui,view]:
		var nodes := panels_of(tree)
		for key in nodes:
			if key=="local_map":
				tree.local_map.dismiss()
			elif key!="world_map":
				nodes[key].hide()
	await step()

func region() -> Dictionary:
	var side := 160
	var mask := PackedByteArray()
	mask.resize(side*side)
	mask.fill(1)
	var zones := PackedByteArray()
	zones.resize(side*side)
	return {"id":35,"side":side,"bounds":[side*20,side*20,side,side],"mask":mask,"zones":zones,
		"markers":{"npc":[[3,"Guide",1000,1000]],"monster":[],"gather":[],"portal":[]}}

func good(db:int,id:int,index:int,using:=-1,count:=1) -> Dictionary:
	return {1:db,2:id,3:using,4:3,5:"",6:"",7:0,8:"",9:count,10:0,11:index,12:100,13:1,14:""}

# Dòng túi đồ trong role_data.
func owned(db:int,id:int,index:int,count:=1,using:=-1) -> Dictionary:
	return {1:db,2:id,3:using,4:3 if id==SWORD else 0,7:0,9:count,11:index,12:100,13:1 if id==SWORD else -1}

func role() -> Dictionary:
	return {1:ME,2:"QA",3:0,4:1,5:50,7:5000,12:35,13:958,14:908,15:2,16:200,17:250,18:50,19:60,20:30,21:40,25:60,41:300,45:1,49:5,50:20,
		27:[owned(801,ITEM,0,20),owned(803,746,1,5),owned(810,183,2),owned(811,183,3),owned(820,SWORD,5),owned(821,SWORD,0,1,3)],
		30:"1|21|-1|-1|-1|-1|-1|-1|-1|-1",28:[{1:1,2:21,3:3,4:0,5:0,6:0},{1:2,2:22,3:1,4:0,5:0,6:0},{1:3,2:1,3:1,4:0,5:0,6:0},{1:4,2:3,3:1,4:0,5:0,6:0}]}

func stats(points:int) -> Dictionary:
	var result := {}
	for i in range(1,17):
		result[i] = points+i
	result[17] = {}
	return result

func begin(assets:Dictionary):
	old = Old.new()
	old.assets = assets
	old.infra.image = ImageTexture.create_from_image(Image.create(64,64,false,Image.FORMAT_RGBA8))
	ui = Ui.make()
	root.add_child(old)
	root.add_child(ui)
	view = ui.state.view
	var shared := Data.Assets.new()
	for key in assets:
		shared.set(key,assets[key])
	ui.screen().open(shared)
	view.fit(false)                                          # bản cũ mặc hết các bảng ngay lúc mở
	for name in ["link","hero","world","events","replies"]:
		for key in fields(frame.get(name)):
			parts[key] = name

func finish():
	old.queue_free()
	ui.queue_free()
	session = {}
	await process_frame

func run(entries:Dictionary):
	for name in entries:
		label = name
		await entries[name].call()
		await close_all()

func check_login():
	session = {"phase":"guest"}
	await settle("dang-nhap")
	session = {"phase":"authenticating"}
	await settle("cho-dang-nhap",{"login_wait":"server"})
	session = {"phase":"servers","recent":1,"servers":[{"title":"Gần đây","servers":[]},{"title":"Cụm 1","servers":[{"id":1,"name":"Một","state":1}]}]}
	session.servers = []
	await settle("chon-server")
	await step({"failure":"Máy chủ bảo trì"})
	session = {"phase":"roster","choices":[{"id":ME,"name":"QA","level":50,"faction":1,"sex":0}]}
	session.choices = []
	await settle("chon-nhan-vat")
	session = {"phase":"creation","villages":[1,2]}
	await settle("tao-nhan-vat")

func enter():
	var bytes := Proto.encode("role_data",role())
	var driver = old.infra.connection.driver
	driver.role_id = ME
	driver.role_name = "QA"
	driver.character = Proto.decode("role_data",bytes)
	driver.character[56] = {1:{1:1,2:5,3:50}}
	driver.preferences.load_role("")
	driver.map_id = 35
	driver.spawn = Vector2(958,908)
	driver.active = true
	session = {}
	old.infra.connection.phase = "loading_region"
	var definition:Dictionary = old.assets.tables.maps["35"]
	await settle("vao-map",{"loading":{"name":definition.Name,"region":definition,"spawn":Vector2(958,908),"actors":true,"percent":40}})
	check(ui.state.map_id==35,"mã map theo dữ liệu map đang vào")
	old.infra.connection.phase = "playing"
	old.infra.region = region()
	await step()
	check(old.ui.cover.visible==view.cover.visible,"màn che lúc vừa vào map")
	for i in 90:
		await step()
		if not old.ui.cover.visible:
			break
	await settle("hud")
	check(not view.cover.visible,"cảnh đủ thì bỏ màn che")

func tap(button:String,path:Array) -> Callable:
	return func(tree):
		var node = tree
		for key in path:
			node = node.get(key)
		check(node is BaseButton,button)
		node.pressed.emit()

func press(name:String,path:Array,extra:={},shown:="") -> void:
	label = name
	await step(extra,[tap(name,path)])
	await settle(name)
	if shown:
		check(ui.actions().surface().panels.has(shown),"bấm nút thì mở bảng "+shown)
		check(not ui.actions().surface().click_ready,"bảng đang mở thì chặn cảnh")

func intents(rows:Array) -> Array:
	return [func(tree): tree.events.append_array(rows.duplicate(true))]

func check_bag():
	await step({},[func(tree): tree.bottom.select(true,true)])
	await step({},[func(tree): tree.bottom.request_bag()])
	await settle("tui-do")
	check(ui.actions().surface().panels.has("bag"),"nút Túi đồ mở túi")
	await step({},[func(tree): tree.bag.show_item(first_item(tree.bag))])
	await settle("chi-tiet-mon")
	var buttons:Array = view.item_details.actions.get_children()
	check(view.item_details.visible and not buttons.is_empty(),"chi tiết món có nút thao tác")
	for i in buttons.size():
		var index := i
		await step({},[func(tree): tree.item_details.actions.get_child(index).pressed.emit()])
		await settle("thao-tac-mon-%d"%i)
		await step({},[func(tree): tree.bag.prompt.hide(); tree.bag.show_item(first_item(tree.bag))])
		await step()
	await goods_change(9)
	await settle("tui-doi")
	# Đang bị choáng: túi từ chối và báo lý do, không gửi gì.
	old.game.conditions.active[6] = 9.0
	await step()
	ops_seen.erase("bag_modify")
	await step({},[func(tree): tree.events.append(first_item(tree.bag).entry.actions.filter(func(row): return row.intent.action in ["use","discard"])[0].intent.duplicate(true))])
	check("khống chế" in view.bag.selected.text and not ops_seen.has("bag_modify") and not view.bag.prompt.visible,"bị choáng thì túi báo lý do: "+view.bag.selected.text)
	await settle("tui-bi-choang")
	old.game.conditions.active.erase(6)
	await step()

# Server đổi số lượng món 801.
func goods_change(count:int):
	old.infra.connection.driver.ingest(Frames.frame(131,Direct.write("item_delta",[0,1,801,1,0,1,count,0])))
	await step()

func first_item(bag):
	for node in bag.find_children("*","Button",true,false):
		if node.get("entry") is Dictionary and node.entry.has("source"):
			return node
	return null

func check_profile():
	await step({"profiles":[{1:stats(3),2:true}]})
	await settle("nhan-vat")
	check(not view.profile.gear.slots.is_empty(),"bảng Nhân vật có trang bị")
	await step({},[func(tree): tree.profile.panel.hide()])
	await step({"profiles":[{1:stats(3),2:true}]})
	# main.gd dựng lại trang bị mỗi lần mở; module dùng lại bản cuối khi game không gửi nữa.
	await settle("nhan-vat-mo-lai")
	view.profile.panel.hide()
	await process_frame
	send_view("profile",{"attributes":stats(3)})
	check(not view.profile.gear.slots.is_empty(),"mở lại thì vẫn có trang bị")
	await settle("nhan-vat-mo-lai-2")
	await step({"profiles":[{1:stats(2),2:false},{"allocated":true}]})
	await settle("cong-diem")
	await step({},[func(tree): tree.profile.gear.reserve.button_pressed = true])
	await settle("bo-du-phong")
	await step({},[func(tree): tree.profile.gear.reserve.button_pressed = false])

func check_skills():
	session = {"points":9}
	for data in [["open",0],["info",0],["more",1],["tab",1],["keys",0]]:
		await step({},[func(tree): tree.skill_tree.emit(data[0],data[1])])
		await settle("ky-nang-"+data[0])
	await step({},[func(tree): tree.hotkeys.show_group(0)])
	await step({},[func(tree): tree.hotkeys.reset(); tree.hotkeys.hide(); tree.item_details.hide()])
	old.tree.added = {1:1}
	await step({},[func(tree): tree.skill_tree.emit("tab",0)])
	await settle("ky-nang-hoi-lai")
	check(opened_once.has("skills_confirm"),"đổi trang khi còn điểm chưa lưu thì hỏi lại")
	session = {}

func check_settings():
	await press("thiet-lap",["settings","launch"],{},"settings")
	await step({},[func(tree): tree.settings.finish(true)])
	await settle("luu-thiet-lap")
	await step({},[func(tree):
		var fight = tree.auto_panel.launch
		if not fight.has_method("choose"):                       # bản cũ mở thẳng bảng
			fight.pressed.emit()
			return
		fight.menu.show()
		fight.choose(3)])
	await settle("tu-danh")
	check(ui.actions().surface().panels.has("auto_panel"),"dòng Thiết lập của nút tự đánh mở bảng")
	await step({},[func(tree): tree.auto_panel.finish(true)])
	await settle("luu-tu-danh")
	await step({},[func(tree): tree.bottom.pending.append({"op":"lock_move"})])
	await settle("khoa-di-chuyen")
	await step({},intents([{"op":"outfit"}]))
	await settle("doi-trang-phuc")

func check_shop():
	var listing := func(id,price): return {1:id,2:ITEM,3:-1,4:0,5:0,6:0,7:0,8:0,9:0,10:0,11:0,12:price,13:-1,14:-1}
	var tab := {1:"Tạp hóa",2:7,3:[listing.call(1,20),listing.call(2,30)],4:0,5:0,6:"",7:"",8:[good(901,ITEM,3)]}
	session = {"funds":[9000,9000,0,0]}
	await step({"shop":{"open":true,"tab":tab}})
	await settle("cua-hang")
	await step({},[func(tree): tree.shop.select(1)])
	await step({},[func(tree): tree.shop.show_details()])
	await settle("cua-hang-chi-tiet")
	session = {"funds":[25,9000,0,0]}
	await settle("cua-hang-doi-tien")
	await step({"shop":{"open":false,"tab":tab}})
	await settle("cua-hang-cap-nhat")
	await close_all()
	await step({"tokens":{1:[tab],2:[],3:[]}})
	await settle("cua-hang-dong")
	session = {}

func check_trade():
	await step({"stall":{"mode":"sell","data":{1:0,2:ME,3:"QA",4:"Gian",5:[good(701,ITEM,0)],6:{701:15},7:0,8:0}},"has_stall":true})
	await settle("ban-hang")
	await goods_change(8)
	await settle("ban-hang-doi-tui")
	await close_all()
	var deal := {"open":true,"ticket":4,"confirmed":false,"name":"Bình","valid":true,"mine":[good(702,ITEM,0)],"theirs":[],
		"offer":10,"receive":50,"fixed":false,"other":false,"ready":false}
	await step({"trade":deal})
	await settle("giao-dich")
	await goods_change(7)
	await settle("giao-dich-doi-tui")
	local_notices = ["Không đủ tiền","Vật phẩm không tồn tại!"]
	await step({},intents([{"op":"trade","warning":"Không đủ tiền"}]))
	await settle("giao-dich-bao-thieu")
	await step({"trade":{"open":false}})
	await close_all()
	session = {"warehouse":{"open":true,"changed":true,"rows":[good(703,ITEM,0)],"silver":50}}
	await settle("thuong-kho")
	session = {}
	local_notices = []

func check_forge():
	for pick in [["UIEnhance","enhance"],["UISignetEnhance","signet"],["UIEquipLevelUp","level_up"]]:
		await step({"windows":[{"open":true,"name":pick[0],"args":[]}]})
		await settle(pick[1])
		check(ui.actions().surface().panels.has(pick[1]),"mở bảng "+pick[1])
		var event := {"action":"submit","owner":ME,"selection":old.ui.get(pick[1]).state.get("selection")}
		await step({},[func(tree): tree.get(pick[1]).events.append(event.duplicate(true))])
		await step({},[func(tree): tree.get(pick[1]).events.append({"action":"close"})])
		await settle(pick[1]+"-dong")
		check(not ui.actions().surface().panels.has(pick[1]),"đóng bảng "+pick[1])
	await step({"windows":[{"open":true,"name":"UICrystalStoneSynthesis","args":[]}]})
	await settle("huyen-tinh")
	await close_all()
	await step({"energy":[500,500]},intents([{"op":"production","action":"open","id":0}]))
	await settle("che-tao")
	await step({},intents([{"op":"production","action":"tab","id":1}]))
	await settle("che-tao-tab")
	for pick in [["category","categories"],["kind","kinds"],["level","levels"]]:
		var choices := last_choices
		if choices.cards.is_empty() and choices[pick[1]]:
			await step({},intents([{"op":"production","action":pick[0],"id":choices[pick[1]].keys()[0]}]))
	await step()
	var cards:Array = last_choices.get("cards",[])
	if cards:
		await step({},intents([{"op":"production","action":"select","id":cards[0].recipe}]))
	await settle("che-tao-cong-thuc")

func check_inputs():
	var window := {"open":true,"name":"submission","command":50078,"title":"Nộp","message":"Nộp thuốc","detail":"","required":true,"tag":"t"}
	await step({"windows":[{"open":true,"name":"UIGiftCode","args":[]}]})
	await settle("ma-qua")
	await step({},[func(tree): tree.submission.code.text = "ABC"])
	# Bảng khác che lên rồi đóng: chữ đang gõ còn nguyên.
	await step({"windows":[window]})
	await settle("nop-do")
	await step({},[func(tree): tree.submission.inspect(first_item(tree.submission.bag),0,true)])
	await settle("nop-do-chi-tiet")
	await step({},[func(tree): tree.item_details.actions.get_child(0).pressed.emit()])
	await settle("nop-do-dat-len")
	await step({},[func(tree): tree.submission.inspect(first_item(tree.submission.bag),0,true)])
	# Món đã rời túi: game từ chối, chi tiết món mở lại.
	await step({},[func(tree): tree.item_details.actions.get_child(0).pressed.emit()])
	await settle("nop-do-dat-lai")
	await step({},[func(tree): tree.item_details.hide(); tree.submission.hide()])
	await settle("ma-qua-hien-lai")
	check(view.submission.code.visible and view.submission.code.text=="ABC","chữ mã quà còn nguyên")

func check_people():
	await step({"people":[[111,{1:18,2:"Bình",3:0,4:1,5:40,27:[good(601,ITEM,0,3)]}],[50055,18,1]]})
	await settle("xem-nguoi-khac")
	await close_all()
	var member := {"name":"QA","level":40,"map":35,"x":1200,"y":1000,"hp":100,"max_hp":120,"portrait":1,"faction":1,"sex":0,
		"outfit":{1:-1,3:SWORD,0:-1,15:-1},"forge":3,"series":1}
	await step({"team":{"id":4,"leader":ME,"tip":"Đã vào đội","requests":[],"invite":{},"show_team":true,"members":{ME:member}}})
	await settle("doi")
	await close_all()
	await step({"guild":{"donated":500,"rank":0,"family_rank":0,"silver":100}})
	await settle("bang-hoi")
	await close_all()
	await step({"mail":{"open":true,"selected":5,"detail":true,"letters":[{1:5,2:0,3:"Hệ thống",4:"Quà",5:"Nội dung",6:"",7:0,8:0,9:0,10:1,
		11:"",12:"",13:10,14:20,15:[good(1,ITEM,0)]}]}})
	await settle("thu")
	await close_all()
	await step({},intents([{"op":"whisper","name":"Bình"}]))
	await settle("chat")
	await step({"chat":[{1:"Bình",2:"QA",3:"Chào",4:5}]},[func(tree): tree.chat.draft.text = "xin "])
	await settle("chat-tin-moi")
	await step({},[func(tree): tree.chat.locate.pressed.emit()] if "locate" in view.chat else [])
	await step({},[func(tree): tree.chat.panel.hide()])

func check_quests():
	var tasks := [{1:71,2:100,3:0,4:0,5:0,6:0,7:0,8:1},{1:72,2:102,3:0,4:0,5:0,6:0,7:0,8:1}]
	await step({"tasks":[{"command":104,"tasks":tasks,"history":[]}]})
	await step({},[func(tree): tree.book.request(0)])
	await settle("nhiem-vu")
	await step({},[func(tree): tree.events.append({"op":"quest_detail","id":100})])
	await settle("nhiem-vu-chi-tiet")
	check(ui.actions().surface().book_quest==100,"Surface.book_quest theo nhiệm vụ đang xem")
	await step({"tasks":[{"command":104,"tasks":tasks,"history":[]}]})
	await settle("nhiem-vu-cap-nhat")
	await step({},intents([{"op":"quest_detail","id":100,"follow":true}]))
	await settle("nhiem-vu-tim-duong")
	await close_all()
	await step({"dialog":{"npc":3,"title":"Guide","body":"Chào","items":[{"id":100,"quantity":2,"bound":true}],"choices":[{"key":1,"text":"Nhận"}],"selectable":true}})
	await settle("hoi-thoai")
	await step({},[func(tree): tree.dialogue.hide()])
	await step({},[func(tree): tree.agenda.select(3)])
	await settle("lich")

func check_map():
	var event := InputEventScreenTouch.new()
	event.pressed = true
	event.position = radar_point()
	old.touch(event)
	ui._input(event)
	ui._unhandled_input(event)
	check(ui.actions().hit(event.position).where==Hit.CONTROL,"radar thuộc về ui")
	label = "ban-do"
	ops_seen.erase("open_map")
	await step()
	check(ops_seen.has("open_map"),"chạm radar thì ra open_map")
	await settle("ban-do")
	check(ui.actions().surface().panels.has("local_map"),"mở bản đồ")
	await step({},[func(tree): tree.local_map.change_tab()])
	await settle("ban-do-the-gioi")

func radar_point() -> Vector2:
	var size := root.get_visible_rect().size
	for x in range(int(size.x)-1,0,-8):
		for y in range(0,int(size.y/2),8):
			if view.radar.hits_map(Vector2(x,y),size):
				return Vector2(x,y)
	fail("không tìm thấy radar")
	return Vector2.ZERO

func check_events():
	await step({"boards":[[50072,{"kind":0,"success":true,"enabled":[true,true,true,true],"storage":800,"stage":0,"pos":4,"bet":10}]]})
	await settle("vo-so")
	await close_all()
	await step({"boards":[[50095,{"step":0,"rows":[[ITEM,2],[3141,1]]}]]})
	await settle("vong-dau")
	await close_all()
	var prizes := range(28).map(func(i): return {1:ITEM,2:i+1,3:i%4})
	await step({"boards":[[50154,{1:prizes,2:-1,3:[0]}]]})
	await settle("vong-quay")
	await close_all()
	await step({"boards":[[50135,{"action":0,"key":"1_2_0_0_0","claim":false,"start":true,"left":3}]]})
	await settle("chuc-phuc")
	await step({"boards":[[50135,{"action":1,"key":"1_2_0_0_0","claim":true,"start":false,"left":2,"rounds":1,"stop":2}]]})
	for i in 200:
		await step()
		if not old.prayer.rolling:
			break
	await settle("chuc-phuc-xong")
	await close_all()
	await step({"bonus_updates":[{1:false,2:[{1:ITEM,2:1}]}]})
	await settle("tang-thuong")
	var next:Dictionary = old.ui.resource_bonus.state.next()
	view.resource_bonus.state.next()
	await step({},intents([next]))
	await settle("tang-thuong-tai-xong")
	await step({"bonus_updates":[null]})
	await step({"item_hints":[{"item":ITEM,"row":good(5,ITEM,0),"amount":2}]})
	await settle("nhan-mon")
	await step({"rewards":["Nhận được kinh nghiệm",{"currency":1,"amount":50}],"tip":"Mẹo","portal_error":"Chưa đủ cấp"})
	await settle("tien-va-bao")
	for name in ["agenda","welfare","rank","shells","prayer"]:
		await step({},intents([{"op":"top_function","action":name}]))
		await settle("chuc-nang-"+name)
		await close_all()
		await step({},[func(tree): tree.query_progress.clear(); tree.people.panel.hide(); tree.welfare.dismiss()])

func check_prompts():
	await step({"prompt":{2:2,4:"Đồng ý không?",5:[]}})
	await settle("cau-hoi-server")
	check(ui.actions().surface().panels.has("confirm"),"câu hỏi của server hiện một lần")
	await step({},[func(tree): tree.message_box.hide()])
	old.infra.connection.driver.character[16] = 0
	await step({"revival":{"message":"Bị thương","allowed":true}})
	await settle("hoi-sinh")
	check(not ui.actions().surface().click_ready,"bảng hồi sinh chặn cảnh")
	old.infra.connection.driver.character[16] = 200
	# Câu hỏi của game: đánh người ở gần.
	old.infra.connection.driver.ingest(Frames.frame(110,Proto.encode("role_data_mini",{1:1,2:18,3:"Bình",4:0,5:1,6:1,7:40,8:970,9:920,
		10:2,11:100,12:120,15:-1,16:-1,18:-1,19:-1,20:-1,25:1})))
	for i in 5:
		await step()
	await step({},intents([{"op":"fight","role":18,"name":"Bình","points":0}]))
	await settle("hoi-tuyen-chien")
	check(ui.actions().surface().panels.has("confirm"),"game hỏi trước khi tuyên chiến")
	await step({},[func(tree): tree.message_box.hide()])
	await step({},intents([{"op":"fight","role":77,"name":"Lạ","points":0},{"op":"fight","role":18,"confirmed":true}]))
	await step({"revival":{"close":true}})
	# Máu về 0, server chưa gửi tin hồi sinh.
	old.infra.connection.driver.character[16] = 0
	await settle("het-mau")
	check(view.revival.visible,"hết máu thì hiện bảng hồi sinh")
	old.infra.connection.driver.character[16] = 200
	await settle("song-lai")
	check(not view.revival.visible,"sống lại thì đóng")

# Quy điểm chạm: so với các câu hỏi main.gd đặt cho ui, trên lưới điểm.
func check_touch():
	for menu in [false,true]:
		await step({},[func(tree): tree.bottom.select(menu,true)])
		await settle("cham-menu" if menu else "cham-chieu")
		var size := root.get_visible_rect().size
		var tree = old.ui
		var kinds := {}
		for down in [true,false]:
			var event := InputEventScreenTouch.new()
			event.pressed = down
			ui._input(event)
			for x in range(0,int(size.x),16):
				for y in range(0,int(size.y),16):
					var point := Vector2(x,y)
					var slot:int = tree.quick_at(point)
					var control:bool = tree.radar.hits_map(point,size) or tree.bag_at(point) or tree.hud.effect_hits.any(func(hit): return hit[0].has_point(point))
					if down:
						control = control or (tree.bottom.blocks_attack(point,size,0) and not tree.bag_at(point))
					elif slot<0:
						control = control or tree.layers.blocks_release(point)
					var expected:int = Hit.CONTROL if control else (Hit.SKILL if slot>=0 else Hit.WORLD)
					var hit := ui.actions().hit(point)
					kinds[hit.where] = true
					if hit.where!=expected or (expected==Hit.SKILL and hit.slot!=slot):
						fail("điểm %s %s: main %d ô %d, module %d ô %d"%[point,"đặt" if down else "nhấc",expected,slot,hit.where,hit.slot])
						return
		check(kinds.has(Hit.WORLD) and kinds.has(Hit.CONTROL) and (menu or kinds.has(Hit.SKILL)),"lưới điểm có đủ loại")
	ui._input(InputEventScreenDrag.new())
	check(ui.actions().hit(radar_point()).where==Hit.WORLD,"đang kéo thì vẫn là việc của cảnh")

func check_quick():
	await step({},[func(tree): tree.quick_items.events.append({"slot":1,"hold":true})])
	await step({},[func(tree): tree.npc_talk.requested = 3; tree.stall_labels.selected = 18])
	check(ops_seen.has("quick_item") and ops_seen.has("talk_npc") and ops_seen.has("visit_stall"),"ô thuốc, nói chuyện, gian hàng")

func check_leave():
	await step({},[func(tree): tree.bottom.select(true,true)])
	await step({},[func(tree): tree.bottom.request_bag()])
	old.infra.connection.phase = "loading_region"
	await settle("doi-map",{"loading":{"name":old.assets.tables.maps["6"].Name,"percent":10}})
	check(ui.state.map_id==6,"mã map theo tên khi chưa có dữ liệu map")
	check(not ui.actions().surface().panels.has("bag"),"đổi map thì đóng túi")
	old.infra.connection.phase = "disconnected"
	await settle("mat-ket-noi")
	check(view.offline.visible,"mất kết nối")

func check_watch(assets:Dictionary):
	begin(assets)
	old.flow.spectating = true
	old.game.spectating = true
	old.ui.read_only()
	ui.read_only()
	var watch := {"name":"Bot","ended":"","detail":"","rejoining":false,"loading":{},"attributes":stats(4),"grip":0,"note":""}
	session = {"spectator":watch}
	old.infra.connection.phase = "guest"
	await enter_watch(watch)
	label = "khán giả"
	await step({},[func(tree): tree.bottom.select(true,true)])
	await step({},[func(tree): tree.bottom.request_bag()])
	await settle("xem-tui-do")
	check(ui.actions().surface().panels.has("bag") and not ui.actions().surface().click_ready,"khán giả mở được túi, không chạm được cảnh")
	await step({},[func(tree): tree.bag.show_item(first_item(tree.bag))])
	await settle("xem-chi-tiet")
	check(view.item_details.visible and view.item_details.actions.get_child_count()==0,"chi tiết món không có nút")
	await close_all()
	await step({},[tap("nhân vật",["profile","launch"])])
	await settle("xem-nhan-vat")
	check(view.profile.panel.visible and view.watch_dim.dimmed(view.profile.swap),"xem nhân vật, không đổi bộ")
	await close_all()
	await step({},[func(tree): tree.skill_tree.emit("open")])
	await settle("xem-ky-nang")
	check(view.skill_tree.panel.visible and view.watch_dim.dimmed(view.skill_tree.apply),"xem kỹ năng, không cộng điểm")
	await finish()

func enter_watch(watch:Dictionary):
	await enter()
	session = {"spectator":watch}
	await step()

func compare_main():
	var loader := Loader.new()
	var base := ProjectSettings.globalize_path("res://../out/http/v2")
	var assets:Dictionary = await loader.load_set(base+"/world.zip",base+"/actors.zip",{"percent":0})
	begin(assets)
	label = "ngũ hành"
	check(str(ui.state.elements)==str(Actors.elements(assets.visuals.elements)),"bảng ngũ hành khác game")
	await check_login()
	await enter()
	await run({"túi":check_bag,"nhân vật":check_profile,"kỹ năng":check_skills,"thiết lập":check_settings,"cửa hàng":check_shop,
		"mua bán":check_trade,"cường hóa":check_forge,"nhập đồ":check_inputs,"người khác":check_people,"nhiệm vụ":check_quests,
		"bản đồ":check_map,"hoạt động":check_events,"hồi sinh":check_prompts,"chạm":check_touch,"ô thuốc":check_quick})
	await check_leave()
	await finish()
	await check_watch(assets)

# Phần không cần gói nội dung

func at(phase:String,change:=func(_frame): pass):
	var next := Data.Frame.new()
	next.update.phase = "ready"
	next.phase = phase
	change.call(next)
	ui.screen().update(STEP,next)
	ui.screen().draw(Ui.Scene.new())
	ui.screen().layout(VIEW,0.0)

func fresh(phase:="playing"):
	ui = Ui.make()
	root.add_child(ui)
	view = ui.state.view
	ui.screen().open(Data.Assets.new())
	at(phase)

func show_view(panel:String,data:Dictionary):
	var next := Ui.PanelView.new()
	next.panel = panel
	next.data = data
	ui.panels().show(next)

func operations(rows:Array) -> Array:
	view.events.append_array(rows.duplicate(true))
	return ui.actions().drain().map(func(i): return [i.op,i.data])

# Mỗi thao tác ra đúng một lần, đủ dữ liệu, đúng thứ tự.
func check_passing():
	label = "thao tác"
	fresh()
	view.settings.panel.show()
	# Thao tác có nguồn hoặc điều kiện riêng, phần so với main.gd kiểm.
	const GUARDED := ["open_bag","submit_editor","quest_detail","bonus_claim","submission","level_up_item","enhance_item","signet_item"]
	var sent := []
	for op in Ui.Intent.OPS:
		if op in GUARDED:
			continue
		var intent := {"op":op}
		for key in Ui.Intent.OPS[op]:
			# Hai bảng này so action với số.
			intent[key] = 1000 if op in ["trade","stall"] else "%s.%s"%[op,key]
		sent.append(intent)
	var got := operations(sent)
	check(got.size()==sent.size(),"đưa vào %d, ra %d"%[sent.size(),got.size()])
	for i in mini(got.size(),sent.size()):
		check(got[i][0]==sent[i].op,"sai thứ tự ở %s"%sent[i].op)
		for key in Ui.Intent.OPS[sent[i].op]:
			if sent[i].op!="share_location":
				check(got[i][1].get(key)==sent[i][key],"%s mất %s"%[sent[i].op,key])
	check(ui.actions().drain().is_empty(),"thao tác không ra lần hai")
	# Điều kiện của màn hình.
	view.settings.panel.hide()
	check(operations([{"op":"confirm_quit"},{"op":"settings_quit"}]).is_empty(),"thoát game cần bảng Thiết lập đang mở")
	check(operations([{"op":"bonus_claim"},{"op":"quest_detail","id":1},{"op":"submit_editor","text":"","role":1}]).is_empty(),"bảng đã đóng thì bỏ thao tác")
	check(operations([{"op":"quest_detail","id":1,"db":2,"mini":true}]).size()==1,"theo nhiệm vụ từ bảng nhỏ")
	check(operations([{"op":"submission","action":"send","submit_revision":-5}]).is_empty(),"bảng nộp đồ đã đổi thì bỏ thao tác cũ")
	check(operations([{"op":"use_items","ids":[1],"item":{},"dialog_revision":-5}]).is_empty(),"hội thoại đã đổi thì bỏ thao tác cũ")
	check(operations([{"op":"trade","action":1,"warning":"x"},{"op":"stall","action":2,"warning":"x"}]).is_empty(),"thao tác bị cảnh báo thì chỉ hiện dòng báo")
	view.bag.show()
	check(operations([{"op":"stall","action":1}]).size()==1 and not view.bag.visible,"mở gian hàng thì đóng túi")
	view.enhance.show()
	view.enhance.events.append({"op":"enhance_item","action":"add"})
	check(str(operations([{"op":"enhance_item","action":"kind"}]))==str([["enhance_item",{"action":"add"}],["enhance_item",{"action":"kind"}]]),"thao tác cường hóa ra một lần, theo thứ tự")
	view.enhance.hide()
	check(operations([{"op":"enhance_item","action":"kind"}]).is_empty(),"bảng cường hóa đã đóng thì bỏ")
	view.npc_talk.requested = 3
	at("disconnected")
	ui.actions().drain()
	at("playing")
	check(ui.actions().drain().is_empty(),"nút nói chuyện của map trước không chạy ở map sau")
	ui.free()

# Đăng nhập bằng chính form. Mật khẩu chỉ có trong Intent login.
func check_password():
	label = "mật khẩu"
	fresh("guest")
	ui.panels().prefill("ten","bi-mat",true)
	check(view.form.form.user.text=="ten" and view.form.form.password.text=="bi-mat" and view.form.form.remember.visible,"điền sẵn tài khoản đã lưu")
	view.form.form.sign_in.pressed.emit()
	var got := ui.actions().drain()
	check(got.size()==1 and got[0].op=="login" and got[0].data.password=="bi-mat","bấm Đăng nhập ra một thao tác login")
	got.clear()
	for part in [ui.state,ui.profile,ui.dialogs,ui.window,ui.boards,ui.controls,ui.window.boot,ui.window.phases]:
		for property in part.get_property_list():
			if property.usage&PROPERTY_USAGE_SCRIPT_VARIABLE and property.type!=TYPE_OBJECT:
				check(not "bi-mat" in str(part.get(property.name)),"mật khẩu còn trong "+property.name)
	ui.free()

func boot(phase:String,change:=func(_update): pass,seconds:=STEP):
	var next := Data.Frame.new()
	next.update.phase = phase
	next.update.version = "9"
	if phase in ["download","ready"]:
		next.update.progress = {"file":"world.zip","files":2,"complete":2 if phase=="ready" else 1,"done":50,"total":100,"percent":40,"speed":9}
	change.call(next.update)
	ui.screen().update(seconds,next)
	ui.screen().layout(VIEW,0.0)

# Màn khởi động: giữ một giây khi tải xong và khi cấu hình xong, hỏi trước khi tải.
func check_boot():
	label = "khởi động"
	ui = Ui.make()
	root.add_child(ui)
	view = ui.state.view
	boot("checking")
	check(ui.actions().screens().is_empty(),"đang kiểm tra thì chưa có màn tải")
	boot("confirm")
	check(ui.actions().screens().is_empty(),"chờ trả lời thì cất màn tải")
	boot("download",func(update): update.percent = 40)
	check(ui.actions().screens()==["resource-update"],"đang tải")
	boot("ready")
	check(ui.screen().holding(),"tải xong thì giữ màn 100%")
	boot("ready",func(_update): pass,1.1)
	check(ui.screen().holding(),"màn cấu hình cũng giữ một giây")
	# Ảnh tới sau khi màn đã hiện, cùng khung hình.
	var bar := PlaceholderTexture2D.new()
	ui.screen().decorate(Ui.Screen.Art.CONFIG,{"map_track":bar,"map_fill":bar,"map_handle":bar})
	ui.screen().decorate(Ui.Screen.Art.LOGIN,{"role_intro_logo.png":bar})
	check(view.startup.textures.map_track==bar and view.startup.config_logo==bar,"màn cấu hình dùng thanh tiến độ và logo vừa tới")
	boot("ready",func(_update): pass,0.5)
	check(ui.screen().holding(),"chưa đủ một giây")
	boot("ready",func(_update): pass,0.6)
	check(not ui.screen().holding(),"đủ một giây thì mở màn đăng nhập")
	ui.screen().open(Data.Assets.new())
	at("guest")
	check(ui.actions().screens()==["login"],"vào màn đăng nhập")
	ui.free()

# Ảnh chọn nhân vật, trang tài khoản, bản ghi âm, dáng đứng: các cửa main.gd gọi thẳng vào view.gd.
func check_doors():
	label = "các cửa"
	fresh("guest")
	var picture := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	ui.screen().decorate(Ui.Screen.Art.LOGIN,{"role_intro_logo.png":picture})
	check(view.form.form.login_logo.texture==picture,"logo đăng nhập")
	ui.screen().decorate(Ui.Screen.Art.ROSTER,{"skins":{"logo":picture}})
	check(view.cover.logo==picture,"logo màn vào map")
	var page := Ui.AccountPage.new()
	page.page = "register"
	page.error = "Sai mã"
	ui.panels().account(page)
	check(view.access.mode=="register" and view.access.feedback.text=="Sai mã","trang tài khoản theo AccountPage")
	at("playing")
	show_view("chat_place",{"text":"@GOTO_1_2_3"})
	check(view.chat.draft.text=="@GOTO_1_2_3","chèn vị trí vào chat")
	show_view("map_note",{"text":"Không tới được"})
	check(view.local_map.info.text=="Không tới được","dòng chữ dưới bản đồ")
	view.chat.voice.record.text = "Đang ghi"
	ui.panels().recording({"ready":false})
	check(view.chat.voice.record.text=="Ghi âm" and view.chat.voice.send.disabled,"ghi âm hỏng thì trả lại nút, không gửi được")
	ui.panels().recording({"ready":true})
	check(not view.chat.voice.send.disabled,"ghi được thì gửi được")
	check_medicine()
	# Hai hình xem trước cùng nhân vật: mỗi hình hỏi một lần, lần lượt.
	ui.actions().drain()
	for i in 2:
		var preview = preload("res://src/ui/role_preview.gd").new()
		view.add_child(preview)
		view.role_previews.append(preview)
		preview.model_id = 9
		preview.skin = {"Armor":1}
		preview.glow = {"weapon":i+1}
		preview.waiting_for_pose = true
	for i in 2:
		var asked := ui.actions().drain()
		check(asked.size()==1 and asked[0].op=="preview_pose" and asked[0].data.model==9 and asked[0].data.glow=={"weapon":i+1},"hình thứ %d hỏi dáng đứng"%(i+1))
		check(ui.actions().drain().is_empty(),"chưa có trả lời thì không hỏi lại")
		show_view("preview_pose",{"model":9,"poses":[[]],"glow":{}})
	check(ui.actions().drain().is_empty() and not view.role_previews[-1].waiting_for_pose,"có dáng thì thôi hỏi")
	ui.free()

# Uống hết thuốc vừa chọn trước khi lưu: ô trong bảng tự đánh vẫn giữ ảnh, và bảng của game không bị sửa.
func check_medicine():
	var options:Dictionary = preload("res://src/infra/network/preferences.gd").defaults()
	var choices := func(hp:Array): return {"skills":[],"hp":hp,"mp":[],"saved":{"skills":{},"hp":{},"mp":{}}}
	show_view("auto_panel",{"options":options,"choices":choices.call([{"id":7,"title":"Kim sang dược","icon":[]}])})
	view.auto_panel.draft[1][12] = 7
	var next:Dictionary = choices.call([])
	for i in 2:
		show_view("auto_panel",{"options":options,"choices":next})
		check(view.auto_panel.choices.saved.hp.has(7),"lần %d: ô thuốc đang chọn giữ ảnh"%(i+1))
	check(next.saved.hp.is_empty() and options[1][12]==-1,"ui không sửa bảng của game")
	view.auto_panel.panel.hide()

# Bên gọi như file lắp ráp: ui là con của nó, và nó hỏi hit() ngay trong sự kiện.
class Caller extends Node:
	var ui:Ui.Ui
	var seen := []
	func _input(event:InputEvent):
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			seen.append(ui.actions().hit(event.position).where)

func check_fingers():
	label = "hai ngón"
	fresh()
	root.remove_child(ui)
	var caller := Caller.new()
	caller.ui = ui
	caller.add_child(ui)
	root.add_child(caller)
	at("playing")
	# Mỗi ngón một việc, xen kẽ nhau trên cùng một điểm: kéo là việc của cảnh, nhấn và nhấc là của radar.
	for data in [[0,"nhấn"],[1,"kéo"],[0,"nhấc"],[1,"kéo"],[2,"nhấn"],[1,"kéo"],[2,"nhấc"]]:
		var event:InputEvent = InputEventScreenDrag.new() if data[1]=="kéo" else InputEventScreenTouch.new()
		if data[1]!="kéo":
			event.pressed = data[1]=="nhấn"
		event.index = data[0]
		event.position = radar_point()
		root.push_input(event)
	const C := Hit.CONTROL
	const W := Hit.WORLD
	check(caller.seen==[C,W,C,W,C,W,C],"hai ngón xen kẽ: %s"%str(caller.seen))
	caller.free()

func start():
	root.size = Vector2i(VIEW)
	var pack := FileAccess.file_exists("res://../out/http/v2/world.zip")
	check_passing()
	check_password()
	check_boot()
	check_doors()
	check_fingers()
	if pack:
		await compare_main()
	else:
		print("SKIP so với main.gd: không có out/http/v2/world.zip")
	for text in problems:
		printerr("SCRIPT ERROR: ui: ",text)
	if problems.is_empty():
		print("PASS module ui",": %d bảng, %d thao tác so với main.gd"%[opened_once.size(),ops_seen.size()] if pack else "")
	quit(1 if problems else 0)
