extends SceneTree

# So module game với app/main.gd trên cùng dữ liệu (#160, đợt 3a). Mỗi khung hình chạy main.gd thật với ui thật, rồi
# chạy Simulation.step(), draw() của module với cùng tin server và cùng thao tác. Hai bên phải ra cùng lệnh theo cùng
# thứ tự, cùng nội dung từng bảng và cùng dữ liệu vẽ.
# Mỗi bên có một phiên mạng riêng nhận cùng gói tin; lệnh của bên nào đưa vào phiên của bên đó.
#
# Phần chơi thử cần gói nội dung out/http/v2; máy không có gói thì chỉ chạy phần không cần.
const Game = preload("res://src/game/module.gd")
const Data = preload("res://libs/gamedata/src/module.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const Loader = preload("res://src/infra/content/asset_loader.gd")
const Frames = preload("res://tests/social_wire.gd")
const Direct = preload("res://src/infra/network/direct.gd")
const ME := 200108
# Hai bên đọc đồng hồ máy, nên mỗi khung dài đúng PERIOD và module chạy sau main.gd đúng LAG: mốc chờ nào cũng tới hạn ở
# cùng một khung. PERIOD không chia hết các mốc 50, 100, 200 ms của game để không rơi đúng ranh giới.
const PERIOD := 47000
const LAG := 32000
# Máy bận làm main.gd chạy quá LAG thì module trễ nhịp, mốc chờ có thể rơi sang khung khác. Trễ quá mức này là khung hỏng.
const LATE := 1500
const ATTEMPTS := 2
const STEP := PERIOD/1000000.0
const SWORD := 3748

# Phiên mạng thật không có socket: gói tới do test đưa vào, gói gửi đi thì bỏ.
class Driver extends "res://src/infra/network/driver.gd":
	func _process(_delta):
		pass
	func write_frame(_packet:PackedByteArray) -> Error:
		return OK

class OldDriver extends "../out/truoc-module/src/infra/network/driver/session.gd":
	func _process(_delta):
		pass
	func write_frame(_packet:PackedByteArray) -> Error:
		return OK

# Hàm dùng chung cho các lớp trong file này.
class Tool:
	# Mốc đồng hồ máy: hai bên chạy sau nhau vài ms.
	const CLOCKS := ["next","start"]
	static var image := ImageTexture.create_from_image(Image.create(64,64,false,Image.FORMAT_RGBA8))

	# Hình giả đủ để cảnh coi là đã tải.
	static func clip() -> Dictionary:
		return {"image":image,"frames":[[0,0,32,32,0,0],[32,0,32,32,0,0]]}

	static func layers(request:Dictionary) -> Dictionary:
		var dirs := {}
		for i in 8:
			dirs[str(i)] = [5.0]
		return {"action":request.action,"order":{"DEFAULT":{"Dirs":dirs}},
			"parts":{"Armor":{"image":image,"frames":{0:{5:[0,0,32,32,0,0]},1:{5:[32,0,32,32,0,0]}}}}}

	static func link() -> Node:
		var result:Node = load("res://src/infra/network/session.gd").new()
		result.driver.free()
		result.driver = Driver.new()
		return result

	static func file(value:RefCounted) -> String:
		var script:Script = value.get_script()
		return script.resource_path.get_file() if script else ""

	# So sâu, số thực được lệch rất nhỏ. Ảnh và đối tượng so theo tham chiếu.
	static func same(a,b) -> bool:
		if a is Dictionary and b is Dictionary:
			if a.size()!=b.size():
				return false
			for key in a:
				if not b.has(key):
					return false
				if str(key) in CLOCKS:
					continue
				if not Tool.same(a[key],b[key]):
					return false
			return true
		if a is Array and b is Array:
			if a.size()!=b.size():
				return false
			for i in a.size():
				if not Tool.same(a[i],b[i]):
					return false
			return true
		if a is float or b is float:
			return typeof(a) in [TYPE_INT,TYPE_FLOAT] and typeof(b) in [TYPE_INT,TYPE_FLOAT] and absf(a-b)<0.001
		if a is Vector2 and b is Vector2:
			return a.distance_to(b)<2.0
		if a is String and b is String and a.length()==19 and b.length()==19 and a[10]==" " and a[4]=="-":
			# Hạn dùng tính theo giây của đồng hồ, hai bên có thể rơi hai giây liền nhau.
			return absf(Time.get_unix_time_from_datetime_string(a)-Time.get_unix_time_from_datetime_string(b))<=1
		if a is RefCounted and b is RefCounted and not a is Resource:
			# Bản cũ nằm ở folder khác.
			return file(a)==file(b) and a.get_class()==b.get_class()
		return typeof(a)==typeof(b) and a==b

# infra của main.gd: tin lấy từ phiên, lệnh ghi lại, hình tải xong vào cuối khung như bên module.
class Feed extends "../out/truoc-module/src/infra/services.gd":
	signal loaded
	var data := {}
	var region := {}
	var orders := []
	var plans := []
	var queued := []
	# Thao tác ui gửi thẳng cho infra, không qua game.
	var direct := false
	func _init():
		connection.driver.free()
		connection.driver = OldDriver.new()
		perf = connection.driver.perf
	func _ready():
		pass
	func _process(_delta):
		pass
	func session() -> Dictionary:
		return data
	func perform(op:String,order:Dictionary):
		if not direct:
			orders.append([op,order.duplicate(true)])
		connection.perform(op,order.duplicate(true))
	func take_region() -> Dictionary:
		var result := region
		region = {}
		return result
	func queue_tiles(plan:Dictionary):
		plans.append(plan)
	func world_tiles(_id,_ids,_phase,_slots=[],_margin=[]) -> Dictionary:
		return {}
	func layers(request:Dictionary) -> Dictionary:
		queued.append(["layers",request.duplicate(true)])
		await loaded
		return Tool.layers(request)
	func actor_clip(resource,direction,motion) -> Dictionary:
		queued.append(["actor",[resource,direction,motion]])
		await loaded
		return Tool.clip()
	func spell_clip(job:Dictionary) -> Dictionary:
		queued.append(["spell",job.duplicate(true)])
		await loaded
		return {}
	func preview(_id:int) -> Texture2D:
		await loaded
		return null
	func world_pack() -> Dictionary:
		await loaded
		return {}
	func world_art(_pack) -> Dictionary:
		return {}
	func request_outfit() -> Dictionary:
		await loaded
		return {}
	func bonus_listing(_maps) -> Dictionary:
		await loaded
		return {"missing":[{"id":6,"size":900},{"id":35,"size":800}]}
	func download_bonus_map(_id,progress:Dictionary) -> String:
		progress.merge({"total":100,"done":40})
		await loaded
		await loaded
		return "ok"
	func item_rolls(_rows:Array) -> Dictionary:
		return {}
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
	# Chỉ ghi trong khung của main.gd và khi chạm.
	var armed := false
	var depth := 0
	var rows := []
	var view
	func enter(key:String,values:Array):
		if key.begins_with("hotkeys.") and values[0].get("slots",[]).size()==6:    # bản cũ chưa có ba ô thêm (KiemTheMobile#509)
			for i in 3:
				values[0].slots.insert(5,{})
		if armed and depth==0:
			rows.append_array(Expected.rows(key,values,view))
		depth += 1
	func leave():
		depth -= 1

	# Lớp con của một bảng ui, ghi lại những hàm trong danh sách rồi chạy như cũ.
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
			var head := range(total).map(func(i): return "a%d:Variant"%i+("" if i<fixed else "=&\"~none\""))
			var kind:String = type_string(method.return.type) if method.return.type!=TYPE_NIL else ""
			source += "func %s(%s)%s:\n\tvar given := [%s]\n"%[name,",".join(head)," -> "+kind if kind else "",
				",".join(range(total).map(func(i): return "a%d"%i))]
			source += "\tgiven = given.filter(func(v): return not (v is StringName and v==&\"~none\"))\n"
			source += "\ttape.enter(\"%s.%s\",given+%s.slice(given.size()-%d))\n"%[key,name,var_to_str(method.default_args),fixed]
			if kind:
				source += "\tvar result\n"
			for count in range(fixed,total+1):
				source += "\tif given.size()==%d:\n\t\t%ssuper.%s(%s)\n"%[count,"result = " if kind else "",name,
					",".join(range(count).map(func(i): return "a%d"%i))]
			source += "\ttape.leave()\n"
			if kind:
				source += "\treturn result\n"
		var script := GDScript.new()
		script.source_code = source
		assert(script.reload()==OK,source)
		var result = script.new()
		result.tape = tape
		return result

# Bảng ui -> hàm main.gd gọi.
const PANELS := {
	"gains": ["enqueue"], "rewards": ["push"], "item_details": ["display"], "warehouse": ["display"],
	"submission": ["display"], "shop": ["display","refresh","set_inventory"], "tokens": ["open","refresh"],
	"stalls": ["display","set_inventory"], "trade": ["display","set_inventory"],
	"level_up": ["display"], "enhance": ["display"], "signet": ["display"], "crystals": ["display"],
	"crafting": ["refresh","display_components","update_status"], "profile": ["receive"],
	"inspection": ["display","animate"], "skill_tree": ["display","ask"], "hotkeys": ["open","refresh"],
	"auto_panel": ["open","refresh"], "settings": ["open"], "bottom": ["set_locked"],
	"book": ["show_list","show_detail","refresh_status"], "agenda": ["show_day"], "mail": ["receive"],
	"nearby": ["display"], "team": ["receive"], "guild": ["receive"],
	"local_map": ["present","receive","show_world","dismiss"], "shells": ["display"], "draw_panel": ["display"],
	"rounds": ["display"], "prayer": ["display","point","lock"], "resource_bonus": ["receive","progress","finish"],
	"message_box": ["present"], "role_headers": ["update_rows"], "radar": ["refresh"], "monster_face": ["display"],
	"npc_talk": ["display"], "quick_items": ["display"],
}
const FILES := {"level_up":"equip_level_up","bottom":"bottom_bar","book":"quest_book","draw_panel":"prize_draw","message_box":"prompt_stack"}

# Tên bảng của contract -> node của ui cho biết bảng đang mở.
const OPEN := {
	"bag":"bag","item":"item_details","warehouse":"warehouse","submission":"submission","shop":"shop",
	"tokens":"tokens:panel","stall":"stalls","trade":"trade","level_up":"level_up","enhance":"enhance","signet":"signet",
	"crystals":"crystals","crafting":"crafting:panel","profile":"profile:panel","skills":"skill_tree:panel","hotkeys":"hotkeys",
	"auto_panel":"auto_panel:panel","settings":"settings:panel","dialogue":"dialogue","book":"book:panel","agenda":"agenda:panel",
	"mail":"mail:panel","nearby":"nearby:panel","inspection":"inspection","team":"team:panel","guild":"guild:panel",
	"local_map":"local_map","shells":"shells:panel","draw":"draw_panel","rounds":"rounds","prayer":"prayer:panel",
	"bonus":"resource_bonus:box","confirm":"message_box",
}

# Lời gọi ui -> dòng [bảng, dữ liệu] theo contract/view.gd. Bảng vẽ mỗi khung nằm ở "vẽ ...".
class Expected:
	static func rows(key:String,given:Array,view) -> Array:
		var a := []
		for value in given:
			a.append(value.duplicate(true) if value is Dictionary or value is Array else value)
		match key:
			"view.notice": return [["notice",{"text":a[0]}]] if a[0] else []
			"view.wallet": return [["wallet",{"labels":a[0]}]]
			"view.open_bag": return [["bag",{"cells":a[0]}]]
			"view.show_dialog": return [["dialogue",{"state":a[0]}]]
			"view.outfit_status": return [["outfit",{"text":a[0],"loading":a[1]}]]
			"view.draw_state": return [["vẽ cảnh",a[0]]]
			"gains.enqueue": return [["gain",{"row":a[0]}]]
			"rewards.push": return [["reward",{"item":a[0]}]]
			"item_details.display": return [["item",{"card":a[0]}]]
			"warehouse.display": return [["warehouse",{"state":a[0]}]]
			"submission.display": return [["submission",{"state":a[0],"fresh":a[1],"gift":a[0].is_empty()}]]
			"shop.display": return [["shop",{"state":a[0]}]]
			"shop.refresh": return [["shop",{"offers":view.shop.offers.duplicate(true)}]]
			"shop.set_inventory": return [["shop_stock",{"cells":a[0]}]]
			"tokens.open": return [["tokens",{"catalog":a[0]}]]
			"tokens.refresh": return [["tokens",{"catalog":view.tokens.catalog.duplicate(true)}]]
			"stalls.display": return [["stall",{"state":a[0],"limit":a[2]}]]
			"stalls.set_inventory": return [["stall_stock",{"rows":a[0]}]]
			"trade.display": return [["trade",{"state":a[0]}]]
			"trade.set_inventory": return [["trade_stock",{"cells":a[0]}]]
			"level_up.display","enhance.display","signet.display":
				var panel := key.get_slice(".",0)
				if a[0].get("close",false):
					return [["close",{"panel":panel}]]
				return [[panel,{"result":a[0],"cells":a[3]}]] if a[0].has("view") else []
			"crystals.display": return [["crystals",{"state":a[0],"opening":a[2]}]]
			"crafting.refresh": return [["crafting",{"choices":a[0],"depth":a[1]}]]
			"crafting.display_components": return [["crafting_parts",{"parts":a[0]}]]
			"crafting.update_status": return [["crafting_status",{"status":a[0]}]]
			"profile.receive":
				return [["profile",{"attributes":a[0][1]}]] if a[0].has(1) and (a[0][2] or view.profile.panel.visible) else []
			"gear.display_own": return [["profile_gear",{"card":a[0],"state":a[2]}]]
			"inspection.display": return [["inspection",{"card":a[0]}]]
			"skill_tree.display": return [["skills",{"state":a[0],"index":a[1],"restore":a[2]}]]
			"skill_tree.ask": return [["skills_confirm",{"intent":a[0],"group":a[2]}]]
			"hotkeys.open": return [["hotkeys",{"bindings":a[0],"changed":-2}]]
			"hotkeys.refresh": return [["hotkeys",{"bindings":a[0],"changed":8 if a[1]==5 else a[1]}]]
			"auto_panel.open": return [["auto_panel",{"options":a[0],"choices":a[1]}]]
			"auto_panel.refresh": return [["auto_panel",{"choices":view.auto_panel.choices.duplicate(true)}]]
			"settings.open": return [["settings",{"values":a[0]}]]
			"bottom.set_locked": return [["lock_move",{"locked":a[0]}]]
			"book.show_list": return [["book",{"rows":a[0],"side":a[1]}]]
			"book.show_detail": return [["book_detail",{"row":a[0]}]]
			"book.refresh_status": return [["book_status",{"completed":a[0]}]]
			"agenda.show_day": return [["agenda",{"day":a[0]}]]
			"mail.receive": return [["mail",{"state":a[0]}]]
			"nearby.display": return [["nearby",{"people":a[0]}]]
			"team.receive": return [["team",{"state":a[0],"cards":a[5]}]]
			"guild.receive": return [["guild",{"state":a[0]}]]
			"local_map.present": return [["local_map",{"state":a[0]}]]
			"local_map.receive": return [["map_image",{"image":a[1]}]]
			"local_map.show_world": return [["world_map",{"token":a[0],"atlas":a[1],"art":a[2]}]]
			"local_map.dismiss": return [["close",{"panel":"local_map"}]]
			"preview.quest_path": return [["quest_path",{"route":a[0]}]]
			"shells.display": return [["shells",{"state":a[0],"opening":a[1]}]]
			"draw_panel.display": return [["draw",{"state":a[0],"opening":a[1]}]]
			"rounds.display": return [["rounds",{"state":a[0],"gear":a[4],"guide":a[5]}]]
			"prayer.display": return [["prayer",{"state":a[0],"result":a[1]}]]
			"prayer.lock": return [["prayer_spin",{}]]
			"gear.animate","inspection.animate": return [["preview_pose",{"poses":a[0],"glow":a[1]}]]
			"prayer.point": return [["prayer_spin",{"angle":a[0],"selected":a[1]}]]
			"resource_bonus.receive": return [["bonus",{"award":a[0],"missing":a[1],"gear":a[5]}]]
			"resource_bonus.progress": return [["bonus_progress",{"token":a[0],"percent":a[1],"verifying":a[2]}]]
			"resource_bonus.finish": return [["bonus_result",{"token":a[0],"outcome":a[1]}]]
			"message_box.present": return [["confirm",{"prompt":a[0]}]]
			"role_headers.update_rows": return [["vẽ nhãn",a[0]]]
			"radar.refresh":
				# visits() cần chính đối tượng quái, không phải bản sao.
				if a[0].has("sources"):
					a[0].sources = given[0].sources
				return [["vẽ radar",a[0]]]
			"monster_face.display": return [["vẽ quái",maxi(0,a[0]) if a[5] else 0]]
			"npc_talk.display": return [["vẽ nói chuyện",a[0]]]
			"quick_items.display": return [["vẽ thuốc",a[0]]]
		return []

class Old extends "../out/truoc-module/main.gd":
	# Ui của bản cũ, theo đường dẫn tuyệt đối như các file trong folder đó gọi nhau.
	static var OLD_UI := ProjectSettings.globalize_path("res://").path_join("../out/truoc-module/src/ui").simplify_path()
	var tape := Tape.new()
	var assets := {}
	var drained := []
	func _init():
		infra.free()
		infra = Feed.new()
		ui.free()
		ui = Tape.recorder(OLD_UI+"/view.gd","view",["notice","wallet","open_bag","show_dialog","outfit_status","draw_state","show_session"],tape)
		for key in PANELS:
			ui.get(key).free()
			ui.set(key,Tape.recorder("%s/%s.gd"%[OLD_UI,FILES.get(key,key)],key,PANELS[key],tape))
		ui.profile.gear.free()
		ui.profile.gear = Tape.recorder(OLD_UI+"/profile_gear.gd","gear",["display_own","animate"],tape)
		ui.chat.preview.free()
		ui.chat.preview = Tape.recorder(OLD_UI+"/mini_chat.gd","preview",["quest_path"],tape)
		tape.view = ui
	func _ready():
		add_child(infra)
		add_child(post)
		post.world.add_child(game)
		add_child(ui)
		game.open(assets)
		ui.open(assets.textures.duplicate())
		started = true
	func _process(_delta):
		pass
	func handle(intent:Dictionary):
		drained.append(intent.duplicate(true))
		infra.direct = not intent.op in Game.Controls.HANDLES
		super(intent)
		infra.direct = false
	func tick(delta:float):
		tape.armed = true
		super._process(delta)
		tape.armed = false
	func open_map():
		tape.armed = true
		open_local_map()
		tape.armed = false
	func touch(event:InputEvent,control:bool):
		var held:bool = event is InputEventScreenTouch and not event.pressed and event.index in game.skill_buttons.fingers
		tape.armed = true
		_input(event)
		if not held and not control:
			_unhandled_input(event)
		tape.armed = false

# Một cặp: main.gd và module, mỗi bên một phiên.
class Pair:
	var tree:SceneTree
	var old := Old.new()
	var game:Game.Game = Game.make()
	var network:Node = Tool.link()
	var sessions := []
	var frame := Data.Frame.new()
	var parts := {}
	var tick := 0
	var problems := []
	# Bảng -> [dòng của main, dòng của module], cộng dồn mọi khung.
	var tables := {}
	var orders := [[],[]]
	var jobs := [[],[]]
	var cost := [0,0]
	var scene

	# main.gd không giữ khung nhìn trong map (KiemTheMobile#368). Tắt ở đây để so phần còn lại của cảnh;
	# phần giữ khung nhìn do test_camera_edges.gd kiểm.
	class OpenCamera extends "res://src/game/follow.gd":
		static func inside(focus:Vector2,_hero:Vector2,_view:Vector2,_zoom:float,_extent:Vector2) -> Vector2:
			return focus

	func _init(owner:SceneTree,assets:Dictionary,watching:=false):
		tree = owner
		game.field.camera = OpenCamera.new()
		old.assets = assets
		if watching:
			old.flow.spectating = true
			old.game.spectating = true
			game.watch()
		tree.root.add_child(old)
		tree.root.add_child(game)
		if watching:
			old.ui.read_only()
		tree.root.add_child(network)
		sessions = [old.infra.connection,network]
		tree.root.add_child(old.infra.connection)
		var shared := Data.Assets.new()
		for key in assets:
			shared.set(key,assets[key])
		game.simulation().open(shared)
		for name in ["link","hero","world","events","replies"]:
			for property in frame.get(name).get_property_list():
				if property.usage&PROPERTY_USAGE_SCRIPT_VARIABLE:
					parts[property.name] = name

	# Hai bên chạy sau nhau vài ms, nên thứ gì chờ theo đồng hồ máy có thể đổi sớm hoặc muộn hơn. Cảnh chỉ tính là
	# khác khi lệch liên tục quá nhiều khung.
	const PATIENCE := 6
	var streaks := {}
	# Mỗi bên: chấm quái -> [con quái, lượt thứ mấy].
	var met := [{},{}]

	# So với cả hai khung liền trước của bên kia: nhân vật bắt đầu đi sớm hơn một khung thì cả đoạn đường lệch một nhịp.
	var last := {}

	func match_scene(key:String,a,b):
		var before:Array = last.get(key,[null,null,null,null])
		last[key] = [before[2],before[3],a.duplicate(true) if a is Dictionary or a is Array else a,b.duplicate(true) if b is Dictionary or b is Array else b]
		if Tool.same(a,b) or range(4).any(func(i): return Tool.same(before[i],a if i%2 else b)):
			streaks.erase(key)
			return
		streaks[key] = streaks.get(key,0)+1
		if streaks[key]==PATIENCE:
			fail("%s khác:\n  main   %s\n  module %s"%[key,a,b])

	func fail(text:String):
		if problems.size()<12:
			problems.append("khung %d: %s"%[tick,text])

	func each(change:Callable):
		for one in sessions:
			change.call(one)

	func opened(panel:String) -> bool:
		var path:PackedStringArray = OPEN[panel].split(":")
		var node = old.ui.get(path[0])
		return (node if path.size()==1 else node.get(path[1])).visible

	func surface() -> Game.Surface:
		var result := Game.Surface.new()
		result.trial = old.infra.stats()
		result.view = tree.root.get_visible_rect().size
		for panel in OPEN:
			if opened(panel):
				result.panels[panel] = true
		result.skills_shown = old.ui.bottom.showing_skills()
		result.reserve_gear = old.ui.profile.gear.reserve.button_pressed
		result.book_quest = int(old.ui.book.selected.get("id",0)) if old.ui.book.selected else 0
		return result

	func data(source:Dictionary,extra:Dictionary) -> Dictionary:
		source.merge({"rate":60.0,"charge":80})
		source.merge(always.duplicate(true),true)
		source.merge(extra.duplicate(true),true)
		return source

	func fill(source:Dictionary):
		for key in parts:
			if source.has(key) and not (source[key]==null and frame.get(parts[key]).get(key)!=null):
				frame.get(parts[key]).set(key,source[key])
		frame.phase = source.phase
		frame.watch.attributes = source.get("spectator",{}).get("attributes",{})

	func press(point:Vector2,down:bool,index:=0):
		var event := InputEventScreenTouch.new()
		event.index = index
		event.position = point
		event.pressed = down
		send(event)

	func drag(point:Vector2,index:=0):
		var event := InputEventScreenDrag.new()
		event.index = index
		event.position = point
		send(event)

	func send(event:InputEvent):
		var touch := Game.Touch.new()
		touch.event = event
		touch.slot = old.ui.quick_at(event.position)
		var view:Vector2 = tree.root.get_visible_rect().size
		if old.ui.cover.visible or OPEN.keys().any(opened) or old.ui.bag_at(event.position) or old.ui.radar.hits_map(event.position,view):
			touch.where = Game.Touch.Where.CONTROL
		elif touch.slot>=0:
			touch.where = Game.Touch.Where.SKILL
		elif event is InputEventScreenTouch and event.pressed and old.ui.bottom.blocks_attack(event.position,view,old.game.pad_margin):
			touch.where = Game.Touch.Where.CONTROL
		old.touch(event,touch.where==Game.Touch.Where.CONTROL)
		if event is InputEventScreenTouch and touch.slot>=5:                       # bản cũ: 5 vòng sáng, 6 cách nhắm, 7 và 8 tự đánh
			relay(touch)
		game.controls().touch(touch)

	# Ô vòng sáng đổi số, cách nhắm và tự đánh thành thao tác của ui (KiemTheMobile#509).
	var pressed := {}
	func relay(touch):
		var button:int = touch.slot
		touch.slot = 8
		if button==5:
			return
		touch.slot = -1
		touch.where = Game.Touch.Where.CONTROL
		if touch.event.pressed:
			pressed[touch.event.index] = button
		elif pressed.get(touch.event.index)==button:
			var fighting = game.field.skill_buttons
			if button==6:
				game.controls().handle("aim",{"directional":not fighting.directional})
			else:
				game.controls().handle("auto_fight",{"mode":"" if game.field.combat_indicator()==button else ("train" if button==7 else "pk")})

	# Đóng mọi bảng trên màn hình, như người chơi bấm nút đóng.
	func hide_all():
		for panel in OPEN:
			var path:PackedStringArray = OPEN[panel].split(":")
			var node = old.ui.get(path[0])
			(node if path.size()==1 else node.get(path[1])).hide()

	# Mở bản đồ là việc của main.gd, bên module là một thao tác.
	var map_asked := false
	# Bảng có hình nhân vật -> mã đang vẽ.
	var posed := {}
	# Phiếu mất thêm một khung mới xong.
	var slow := []
	# Tin có ở mọi khung.
	var always := {}

	func open_map():
		if old.game.online:
			old.open_map()
		map_asked = true

	# step: wire (gói tin), extra (tin thêm vào session), intents, talk, stall.
	var begun := 0
	var late := 0
	# Đoạn nhiều mốc giờ chạy thưa hơn để máy bận vẫn kịp nhịp.
	var pace := 1

	static func wait_until(time:int):
		while Time.get_ticks_usec()<time:
			OS.delay_usec(mini(500,time-Time.get_ticks_usec()+1))

	func run(step:={}):
		tick += 1
		for bytes in step.get("wire",[]):
			each(func(one): one.driver.ingest(bytes))
		var region:Dictionary = step.get("region",{})
		if region:
			old.infra.region = region.duplicate(true)
			game.simulation().change_region(region.duplicate(true))
		var first := data(sessions[0].snapshot(),step.get("extra",{}))
		var second := data(sessions[1].snapshot(),step.get("extra",{}))
		second.now = first.now
		fill(second)
		var seen := surface()
		var infra = old.infra
		infra.data = first
		# ui báo hình nhân vật vừa hiện ở khung trước.
		var stands := []
		for preview in old.ui.role_previews:
			var look := [preview.model_id,preview.skin]
			if posed.get(preview,[-1])!=look and preview.is_visible_in_tree():
				posed[preview] = look.duplicate(true)
				if preview.model_id!=-1:
					stands.append({"model":preview.model_id,"skin":preview.skin,"male":preview.male,"glow":preview.glow})
		old.drained = []
		old.ui.events.append_array(step.get("intents",[]).duplicate(true))
		var medicine:Array = old.ui.quick_items.events.duplicate(true)
		var forge := {}
		for panel in ["level_up","enhance","signet"]:
			forge[panel] = old.ui.get(panel).events.duplicate(true)
		var talk:int = step.get("talk",0)
		var stall:int = step.get("stall",0)
		old.ui.npc_talk.requested = talk
		old.ui.stall_labels.selected = stall
		var draft:String = old.ui.chat.draft.text
		wait_until(begun+PERIOD*pace)
		begun = Time.get_ticks_usec()
		seed(tick)
		var clock := Time.get_ticks_usec()
		old.tick(STEP)
		cost[0] += Time.get_ticks_usec()-clock
		var controls := game.controls()
		for panel in forge:
			for event in forge[panel]:
				controls.handle(panel+"_item",event)
		for data in stands:
			controls.handle("preview_pose",data)
		if map_asked:
			controls.handle("open_map",{})
			map_asked = false
		for intent in old.drained:
			# Hợp đồng của ui kèm chữ đang gõ; ui cũ để main.gd tự đọc.
			if intent.op=="share_location":
				intent.merge({"draft":draft,"limit":old.ui.chat.draft.max_length})
			# Client thật tách tên thao tác ra khỏi data ở Intent, nên bài này cũng phải đưa data không có op.
			var data:Dictionary = intent.duplicate()
			data.erase("op")
			# Bảng chế tạo mới gộp loại, cấp vào bộ lọc và chế theo số lần (KiemTheMobile#492).
			if intent.op=="production":
				if data.action in ["kind","level"]:
					continue
				if data.action in ["once","all"]:
					data = {"action":"make","times":int(data.action=="once")}
			if intent.op=="hotkey" and data.index==5:          # số mới của ô vòng sáng (KiemTheMobile#509)
				data.index = 8
			controls.handle(intent.op,data)
		for event in medicine:
			controls.handle("quick_item",event)
		if talk:
			controls.handle("talk_npc",{"npc":talk})
		if stall:
			controls.handle("visit_stall",{"id":stall})
		wait_until(begun+LAG*pace)
		if Time.get_ticks_usec()-begun>LAG*pace+LATE:
			late += 1
		seed(tick)
		clock = Time.get_ticks_usec()
		var config := str(frame.hero.auto_config)
		var wanted := game.simulation().step(STEP,frame,seen)
		if str(frame.hero.auto_config)!=config:
			fail("module sửa auto_config của Frame")
		cost[1] += Time.get_ticks_usec()-clock
		var waiting := slow
		slow = []
		var asked := []
		for job in game.loads().take():
			match job.kind:
				Game.Load.Kind.ROLLS: game.loads().complete(job,{})
				Game.Load.Kind.BONUS_LIST: waiting.append([job,{"missing":[{"id":6,"size":900},{"id":35,"size":800}]}])
				Game.Load.Kind.BONUS_MAP:
					job.percent = 40
					slow.append([job,{"outcome":"ok"}])
				Game.Load.Kind.ACTOR: waiting.append([job,Tool.clip()])
				Game.Load.Kind.LAYERS: waiting.append([job,Tool.layers(job.request)])
				_: waiting.append([job,{}])
			match job.kind:
				Game.Load.Kind.LAYERS: asked.append(["layers",job.request.duplicate(true)])
				Game.Load.Kind.ACTOR: asked.append(["actor",[job.request.resource,job.request.direction,job.request.motion]])
				Game.Load.Kind.SPELL: asked.append(["spell",job.request.duplicate(true)])
		var sent := []
		for order in controls.take_orders():
			sent.append([order.op,order.data.duplicate(true)])
			sessions[1].perform(order.op,order.data.duplicate(true))
		collect(controls.take_views())
		clock = Time.get_ticks_usec()
		scene = game.simulation().draw({})
		cost[1] += Time.get_ticks_usec()-clock
		orders[0].append_array(infra.orders.filter(func(row): return row[0]!="location"))
		orders[1].append_array(sent.filter(func(row): return row[0]!="location"))
		var places := [infra.orders,sent].map(func(rows): return rows.filter(func(row): return row[0]=="location"))
		if places[0].size()!=places[1].size():
			fail("số lần báo vị trí khác")
		elif places[0]:
			match_scene("vị trí",places[0][0][1].point,places[1][0][1].point)
		jobs[0].append_array(infra.queued)
		jobs[1].append_array(asked)
		if not Tool.same(infra.plans,[wanted.entrance] if wanted.entrance else []):
			fail("ô vào map khác: %s / %s"%[infra.plans,wanted.entrance])
		infra.orders = []
		infra.queued = []
		infra.plans = []
		draw_check()
		old.tape.armed = true
		infra.loaded.emit()
		old.tape.armed = false
		for pair in waiting:
			game.loads().complete(pair[0],pair[1])
		await tree.process_frame

	func collect(views:Array):
		for view in views:
			if view.panel!="notice" and not Game.View.PANELS.has(view.panel):
				fail("bảng lạ "+view.panel)
			if not view.data.has_all(Game.View.PANELS[view.panel]):
				fail("bảng %s thiếu trường %s"%[view.panel,view.data.keys()])
			if view.panel=="notice" and view.data.text==NO_FOOD and game.field.combat_indicator()==0:
				fail("báo hết thức ăn khi tự đánh tắt")
			var data:Dictionary = view.data.duplicate(true)
			if view.panel=="hotkeys" and data.bindings:                    # bản cũ không đưa cấp kỹ năng (KiemTheMobile#404), test_hand_skill.gd đo
				for list in [data.bindings.slots]+data.bindings.groups:
					for entry in list:
						entry.erase("level")
				plain_keys(data.bindings)
			put(view.panel,data,1)

	# Tên bảng theo thứ tự ra trong khung này: [main, module].
	var turns := [[],[]]
	# Số bảng nhiều nhất cùng ra trong một khung.
	var widest := 0

	# Bảng nào cả hai bên cùng ra trong một khung thì phải ra theo cùng thứ tự.
	func order_check():
		var common := turns.map(func(names): return names.filter(func(name): return name in turns[0] and name in turns[1]))
		widest = maxi(widest,common[0].size())
		if common[0].size()==common[1].size() and common[0]!=common[1]:
			fail("thứ tự bảng khác:\n  main   %s\n  module %s"%common)
		turns = [[],[]]

	func add(panel:String,row,side:int):
		turns[side].append(panel)
		if not tables.has(panel):
			tables[panel] = [[],[]]
		tables[panel][side].append(row)

	# Bảng vẽ lại cùng nội dung thì không tính là một lần đổi.
	const REPEATS := ["lock_move","warehouse","crafting_status","auto_panel","nearby","profile","profile_gear","bonus_progress"]

	func put(panel:String,row:Dictionary,side:int):
		if panel=="shop" and side==1 and not row.state.open:
			row.offers = row.state.offers
		if panel=="bonus_progress" and row.percent==0:
			return
		if panel=="map_note":
			if row.text!=old.ui.local_map.info.text:
				fail("dòng chữ dưới bản đồ khác")
			return
		if panel=="close":
			if side==1 and opened(row.panel):
				fail("module đóng bảng %s, main.gd còn mở"%row.panel)
			return
		var rows:Array = tables.get(panel,[[],[]])[side]
		if panel in REPEATS and rows and Tool.same(rows.back(),row):
			return
		add(panel,row,side)

	func draw_check():
		var drawn := {}
		# prayer.display() rồi prayer.point() là một bảng.
		var rows:Array = old.tape.rows
		for i in range(rows.size()-1,0,-1):
			if rows[i][0]=="prayer_spin" and rows[i-1][0]=="prayer":
				rows[i-1][1].merge(rows[i][1])
				rows.remove_at(i)
		for row in old.tape.rows:
			if row[0].begins_with("vẽ "):
				drawn[row[0]] = row[1]
			else:
				if row[0]=="hotkeys" and row[1].bindings:
					plain_keys(row[1].bindings)
				put(row[0],row[1],0)
		old.tape.rows = []
		order_check()
		var state:Dictionary = drawn.get("vẽ cảnh",{})
		for key in Game.Scene.STATE_KEYS:
			match_scene("cảnh có khóa "+key,state.has(key),scene.state.has(key))
			# Bộ đếm nhịp tiếng chạy theo đồng hồ máy.
			if key=="voice_cycle" and absi(int(state.get(key,0))-int(scene.state.get(key,0)))<=1:
				continue
			if key=="aura" and state.get(key,{}).get("id",-1)==1:
				match_scene("ô vòng sáng sau Đặt lại",{},scene.state.get(key))
				continue
			match_scene("cảnh "+key,state.get(key),plain_bar(scene.state.get(key)) if key=="bar" else scene.state.get(key))
		match_scene("vẽ radar",visits(drawn.get("vẽ radar"),0),visits(scene.radar,1))
		for pair in [["vẽ nhãn",scene.role_rows],["vẽ quái",scene.target_monster],
				["vẽ nói chuyện",scene.talk_target]]:
			match_scene(pair[0],drawn.get(pair[0]),pair[1])
		match_scene("mức hậu kỳ",old.post.preset,game.camera.post.preset)
		match_scene("được thao tác",old.game.alive and old.game.conditions.action_allowed(),scene.can_act)
		if drawn.has("vẽ thuốc"):
			match_scene("thuốc nhanh",drawn["vẽ thuốc"],scene.quick_items)

	# Sau Đặt lại, main.gd hiện đòn đánh thường ở ô vòng sáng và bỏ trống ô chính (KiemTheMobile#480). test_skill_windows.gd đo bản đúng,
	# ở đây bỏ đòn đánh thường (mã 1 tới 9) ở cả hai bên rồi so phần còn lại.
	func plain_keys(bindings:Dictionary):
		bindings.slots = bindings.slots.map(func(slot): return {} if slot.get("id",0)<10 else slot)
		bindings.groups = bindings.groups.map(func(list): return list.filter(func(entry): return entry.id>=10))

	# short, blocked, quiet chỉ bản mới có (KiemTheMobile#409, #416), test_hud_effects.gd kiểm ba trường này.
	func plain_bar(bar):
		var result = bar.duplicate(true) if bar is Array else bar
		for slot in (result if result is Array else []):
			slot.erase("short")
			slot.erase("blocked")
			slot.erase("quiet")
		return result.slice(0,5) if result is Array else result    # ba ô thêm (KiemTheMobile#509) do test_skill_windows.gd đo

	# Radar chỉ hỏi một chấm có còn là con quái cũ không, nên so số lần con quái ở mỗi chấm đổi sang con khác.
	func visits(radar,side:int):
		if not radar is Dictionary or not radar.has("sources"):
			return radar
		var result:Dictionary = radar.duplicate()
		result.sources = radar.sources.duplicate()
		for key in radar.sources:
			var actor = radar.sources[key]
			if actor is Dictionary and actor.has("motion"):
				var known:Array = met[side].get(key,[null,0])
				if not is_same(known[0],actor):
					known = [actor,known[1]+1]
					met[side][key] = known
				result.sources[key] = "lượt %d"%known[1]
		return result

	# Mọi khóa main.gd đưa cho ui phải có trong bảng của module và bằng nhau.
	# Thẻ chi tiết có thêm các mục (KiemTheMobile#447), test_core_item_details.gd đo. Phần cũ của thẻ phải y nguyên.
	static func legacy(row:Dictionary) -> Dictionary:
		row = row.duplicate(true)
		for side in ["main","other"]:
			for key in ["title","forge","tags","sections","coin"]:
				row.get("card",{}).get(side,{}).erase(key)
		return row

	static func covers(panel:Dictionary,row:Dictionary) -> bool:
		return row.keys().all(func(key): return panel.has(key) and Tool.same(row[key],panel[key]))

	# Lệnh đi và ra chiêu mang chỗ đứng lúc gửi: hai bên được lệch tối đa một khung đi bộ. Lệnh khác phải bằng nhau.
	const STRIDE := 16

	static func agree(a:Array,b:Array) -> bool:
		if a[0]!=b[0] or a[0] not in ["motion","cast"]:
			return Tool.same(a,b)
		var one := numbers(a[1])
		var two := numbers(b[1])
		return a[1].keys()==b[1].keys() and one.size()==two.size() and range(one.size()).all(func(i): return absf(one[i]-two[i])<=STRIDE) \
			and a[1].get("skill")==b[1].get("skill") and a[1].get("target") is int==b[1].get("target") is int \
			and (a[1].get("target") is not int or a[1].target==b[1].target)

	static func numbers(data:Dictionary) -> Array:
		var result := []
		for key in ["origin","target","stop","point"]:
			if data.has(key) and data[key] is not int:
				result.append_array([data[key].x,data[key].y])
		for part in str(data.get("path","")).replace("|","_").split("_",false):
			result.append(float(part))
		return result

	# Câu báo field.gd nhắc lại theo đồng hồ máy: chỉ so số lần, được lệch một. Mọi câu khác so đúng thứ tự.
	# Bản cũ báo hết thức ăn mỗi 5 giây cả khi tự đánh tắt, module chỉ báo khi đang tự đánh, một lần mỗi lượt (KiemTheMobile#543).
	const NO_FOOD := "Không tìm thấy thức ăn!"
	const TIMED := [NO_FOOD,"Dữ liệu kỹ năng không tồn tại!"]

	func timed_notices():
		for text in TIMED:
			var counts:Array = tables.notice.map(func(rows): return rows.filter(func(row): return row.text==text).size())
			if counts[1]>counts[0] if text==NO_FOOD else absi(counts[0]-counts[1])>1:
				fail("câu báo \"%s\": main %d lần, module %d lần"%[text,counts[0],counts[1]])
		tables.notice = tables.notice.map(func(rows): return rows.filter(func(row): return row.text not in TIMED))

	# Client mới tải sẵn dáng đánh của vũ khí vừa đổi (#246). Client cũ chỉ xin khi đã ra đòn.
	const STRIKES := ["\"NormalAttack\"]","\"CritAttack\"]","\"Magic\"]"]

	func compare():
		if tables.has("notice"):
			timed_notices()
		for i in maxi(orders[0].size(),orders[1].size()):
			if i>=orders[0].size() or i>=orders[1].size() or not agree(orders[0][i],orders[1][i]):
				fail("lệnh thứ %d khác (%d và %d):\n  main   %s\n  module %s"%[i,orders[0].size(),orders[1].size(),
					orders[0].slice(maxi(0,i-1),i+3),orders[1].slice(maxi(0,i-1),i+3)])
				break
		# Hình xem trước của module xin muộn một khung, nên chỉ so tập hình đã xin.
		var wanted := jobs.map(func(rows): return rows.map(func(row): return row[1] if row[0]=="actor" else row[1].key))
		for side in 2:
			for key in wanted[side]:
				if side==1 and STRIKES.any(func(pose): return str(key).ends_with(pose)):
					continue
				if key not in wanted[1-side]:
					fail("chỉ %s xin hình %s"%[["main","module"][side],key])
		for panel in tables:
			var rows:Array = tables[panel]
			# Kỹ Năng Sống chọn sẵn một món ngay khi mở (KiemTheMobile#465), test_crafting_checks.gd và test_skill_windows.gd đo. Ở đây chỉ so lệnh gửi đi.
			if panel.begins_with("crafting"):
				continue
			if panel=="preview_pose":
				# Hình trong bảng tổ đội không ghi được ở bên main.gd.
				if not rows[0].all(func(row): return rows[1].any(func(other): return covers(other,row))):
					fail("dáng đứng xem trước khác")
				continue
			if rows[0].size()!=rows[1].size():
				fail("bảng %s: main %d lần, module %d lần"%[panel,rows[0].size(),rows[1].size()])
			if panel=="item":
				rows = rows.map(func(list): return list.map(legacy))
			for i in mini(rows[0].size(),rows[1].size()):
				if not covers(rows[1][i],rows[0][i]):
					fail("bảng %s lần %d khác:\n  main   %s\n  module %s"%[panel,i,rows[0][i],rows[1][i]])
					break

	func finish():
		for one in [old,game,network,old.infra.connection]:
			one.queue_free()

func _initialize():
	start.call_deferred()

func region() -> Dictionary:
	var side := 160
	var mask := PackedByteArray()
	mask.resize(side*side)
	mask.fill(1)
	var zones := PackedByteArray()
	zones.resize(side*side)
	return {"id":35,"side":side,"bounds":[side*20,side*20,side,side],"mask":mask,"zones":zones,
		"markers":{"npc":[[3,"Guide",1000,1000]],"monster":[],"gather":[],"portal":[]}}

func wire() -> Array:
	var path:String = (get_script() as Script).resource_path.get_base_dir().path_join("reference/spectator-wire.jsonl")
	var rows := []
	for line in FileAccess.get_file_as_string(path).split("\n",false):
		var row:Dictionary = JSON.parse_string(line)
		if row.kind=="S" and int(row.cmd)!=123:
			rows.append(Frames.frame(int(row.cmd),row.hex.hex_decode()))
	return rows

func enter(pair:Pair,role:Dictionary):
	var bytes := Proto.encode("role_data",role)
	pair.each(func(one):
		one.driver.role_id = ME
		one.driver.role_name = "QA"
		one.driver.character = Proto.decode("role_data",bytes)
		one.driver.character[56] = {1:{1:1,2:5,3:50}}
		one.driver.preferences.load_role("")
		one.driver.map_id = 35
		one.driver.spawn = Vector2(958,908)
		one.driver.active = true
		one.phase = "loading_region")
	var definition:Dictionary = pair.old.assets.tables.maps["35"]
	var loading := {"loading":{"name":"","region":definition,"spawn":Vector2(958,908),"actors":true}}
	for i in 3:
		await pair.run({"extra":loading})
	pair.each(func(one): one.phase = "playing")
	await pair.run({"region":region()})

func role() -> Dictionary:
	return {1:ME,2:"QA",3:0,4:1,5:50,7:5000,12:35,13:958,14:908,15:2,16:200,17:250,18:50,19:60,20:30,21:40,25:60,41:300,45:1,49:5,50:20,
		27:[{1:801,2:100,3:-1,7:0,9:20,11:0,13:-1},{1:803,2:746,3:-1,7:0,9:5,11:1,13:-1},
			{1:810,2:183,3:-1,7:0,9:1,11:2,13:-1},{1:811,2:183,3:-1,7:0,9:1,11:3,13:-1},{1:812,2:184,3:-1,7:0,9:1,11:4,13:-1},
			{1:820,2:SWORD,3:-1,4:3,7:0,9:1,11:5,12:100,13:1}],
		30:"1|21|-1|-1|-1|-1|-1|-1|-1|-1",28:[{1:1,2:21,3:3,4:0,5:0,6:0},{1:2,2:22,3:1,4:0,5:0,6:0},{1:3,2:1,3:1,4:0,5:0,6:0},{1:4,2:3,3:1,4:0,5:0,6:0}]}

# Gọi từng việc rồi chạy vài khung cho phần chờ xong.
func play(pair:Pair,intents:Array,extra:={},rest:=2):
	await pair.run({"intents":intents,"extra":extra})
	for i in rest:
		await pair.run()

func tap(pair:Pair,point:Vector2,rest:=6):
	pair.press(point,true)
	await pair.run()
	pair.press(point,false)
	for i in rest:
		await pair.run()

func check_walk(pair:Pair):
	var view := root.get_visible_rect().size
	for bytes in wire():
		await pair.run({"wire":[bytes]})
	for i in 60:
		await pair.run()
	await tap(pair,view*0.5+Vector2(150,-60),25)
	await tap(pair,view*0.5+Vector2(-120,40),10)
	# Cần điều khiển, kéo, rồi nhả.
	var stick := Vector2(150,view.y-130)
	pair.press(stick,true,3)
	for i in 12:
		pair.drag(stick+Vector2(10*i,-4*i),3)
		await pair.run()
	pair.press(stick,false,3)
	for i in 5:
		await pair.run()
	# Nút kỹ năng.
	var spots := {}
	for x in range(0,int(view.x),16):
		for y in range(0,int(view.y),16):
			spots.get_or_add(pair.old.ui.quick_at(Vector2(x,y)),Vector2(x,y))
	for slot in spots:
		if slot>=0:
			await tap(pair,spots[slot],8)

func check_basic(pair:Pair):
	pair.old.ui.bottom.switch()
	await pair.run()
	for op in ["lock_move","lock_move","jump","sit","sit","mount","open_bag","auto_panel","settings","profile","outfit"]:
		pair.hide_all()
		await pair.run()
		await play(pair,[{"op":op}])
	pair.hide_all()
	await play(pair,[{"op":"save_auto","values":pair.old.auto_options.duplicate(true)}])
	await play(pair,[{"op":"save_settings","values":pair.old.game.display.duplicate()}])
	var calm:Array = pair.old.game.display.duplicate()
	for quality in [2,calm[14]]:
		var values := calm.duplicate()
		values[14] = quality
		await play(pair,[{"op":"save_settings","values":values}])
		if pair.game.camera.post.preset!=quality or not pair.game.camera.world().is_ancestor_of(pair.game.field):
			pair.fail("hậu kỳ mức %d không chạy"%quality)
	for bind in [[0,21],[5,25],[-1,0],[1,1],[0,1]]:
		await play(pair,[{"op":"hotkey","index":bind[0],"id":bind[1]}])
	for day in [0,3]:
		await play(pair,[{"op":"agenda","day":day}])
	pair.hide_all()

func check_bag(pair:Pair):
	var goods:Array = pair.old.infra.connection.driver.character[27]
	await play(pair,[{"op":"open_bag"}])
	for row in goods:
		await play(pair,[{"op":"inspect_item","row":row,"actions":[{"label":"Dùng","intent":{"op":"bag_action"}}]}],{},0)
	# Đổi vị trí, số lượng khi túi đang mở.
	await pair.run({"wire":[Frames.frame(131,Direct.write("item_delta",[0,1,801,1,0,1,9,0]))]})
	var item := {"role":ME,"db":801,"id":100,"using":-1,"site":0,"count":20,"binding":0,"index":0}
	await play(pair,[{"op":"use_items","ids":[801]},{"op":"bag_modify","action":"unequip","item":item}])
	pair.hide_all()
	for event in [{"slot":1,"hold":true},{"slot":1,"select":100,"binding":0},{"slot":1,"hold":false},{"slot":2,"hold":false}]:
		pair.old.ui.quick_items.events.append(event)
		await pair.run()
		await pair.run()
	pair.hide_all()

func check_skills(pair:Pair):
	for data in [["open",0],["info",0],["more",1],["more",1],["less",1],["tab",1],["tab",0],["save",0],["keys",0],["close",0]]:
		await play(pair,[{"op":"tree","action":data[0],"index":data[1]}],{},1)
	await play(pair,[{"op":"tree","action":"open","index":0},{"op":"tree","action":"tab","index":1,"confirmed":true}])
	await play(pair,[{"op":"tree","action":"more","index":0},{"op":"tree","action":"save","index":0,"confirmed":true}])
	# Server đổi điểm khi bảng đang mở.
	await play(pair,[],{"points":9})
	await play(pair,[{"op":"tree","action":"close","index":0,"confirmed":true}])
	pair.hide_all()

func check_travel(pair:Pair):
	pair.open_map()
	for i in 3:
		await pair.run()
	await play(pair,[{"op":"open_world","token":pair.old.ui.local_map.revision}])
	await play(pair,[{"op":"navigate_here","map":35,"position":Vector2(1400,1200)}],{},20)
	await play(pair,[{"op":"navigate_here","map":35,"position":Vector2(-50,20)}])
	pair.hide_all()
	await play(pair,[{"op":"chat_route","map":35,"position":Vector2(1100,900)}],{},10)
	await play(pair,[{"op":"world_travel","destination":35,"npc":3}],{},6)
	await play(pair,[{"op":"world_travel","destination":6}],{},10)
	await play(pair,[{"op":"world_travel","destination":6,"warning":"Không đủ cấp"}])
	var draft:String = pair.old.ui.chat.draft.text
	await play(pair,[{"op":"share_location"}])
	draft = pair.old.ui.chat.draft.text.trim_prefix(draft)
	if pair.tables.get("chat_place",[[],[]])[1]!=[{"text":draft}]:
		pair.fail("vị trí gửi vào chat khác")
	pair.tables.erase("chat_place")

func task(id:int,db:int) -> Dictionary:
	return {1:db,2:id,3:0,4:0,5:0,6:0,7:0,8:1}

func check_quests(pair:Pair):
	await play(pair,[],{"tasks":[{"command":104,"tasks":[task(100,71),task(102,72)],"history":[]}]})
	await play(pair,[{"op":"book"}])
	for id in [100,102]:
		await play(pair,[{"op":"quest_detail","id":id}])
	await play(pair,[{"op":"quest_detail","id":102,"follow":true}],{},8)
	await play(pair,[{"op":"quest_detail","id":100,"follow":true}],{},8)
	await play(pair,[{"op":"abandon","id":100,"db":71},{"op":"abandon","id":100,"db":5}])
	pair.hide_all()
	await play(pair,[{"op":"quest_detail","id":100,"db":71,"mini":true}],{},8)
	await play(pair,[],{"dialog":{"npc":3,"title":"Guide","body":"Chào","items":[{"id":100,"quantity":2,"bound":true}],"choices":[],"selectable":false}})
	pair.hide_all()

func person(id:int,name:String,point:Vector2) -> PackedByteArray:
	return Frames.frame(110,Proto.encode("role_data_mini",{1:1,2:id,3:name,4:0,5:1,6:1,7:40,8:int(point.x),9:int(point.y),
		10:2,11:100,12:120,15:-1,16:-1,18:-1,19:-1,20:-1,25:1}))

func check_people(pair:Pair):
	await pair.run({"wire":[person(18,"Bình",Vector2(1200,1000)),person(19,"Lan",Vector2(900,1050))]})
	for i in 8:
		await pair.run()
	for id in [18,19,77]:
		await play(pair,[{"op":"select_peer","role":id,"enemy":id==18}],{},6)
	await play(pair,[{"op":"fight","role":18,"name":"Bình","points":0}])
	await play(pair,[{"op":"fight","role":77,"name":"Lạ","points":0},{"op":"fight","role":18,"confirmed":true}])
	pair.hide_all()
	pair.old.ui.nearby.panel.show()
	for i in 30:
		await pair.run()
	pair.hide_all()
	await pair.run({"stall":18})
	await pair.run({"stall":18,"extra":{"nearby":{}}})
	for i in 5:
		await pair.run()
	await pair.run({"talk":3})
	for i in 10:
		await pair.run()

const ITEM := 100

func listing(id:int,price:int) -> Dictionary:
	return {1:id,2:ITEM,3:-1,4:0,5:0,6:0,7:0,8:0,9:0,10:0,11:0,12:price,13:-1,14:-1}

func tab(rows:Array) -> Dictionary:
	return {1:"Tạp hóa",2:7,3:rows,4:0,5:0,6:"",7:"",8:[good(901,ITEM,3)]}

func good(db:int,id:int,index:int,using:=-1,forge:=0) -> Dictionary:
	return {1:db,2:id,3:using,4:forge,5:"",6:"",7:0,8:"",9:1,10:0,11:index,12:100,13:1,14:""}

func check_trade(pair:Pair):
	await play(pair,[],{"shop":{"open":true,"tab":tab([listing(1,20),listing(2,30)])}})
	await play(pair,[],{"funds":[9000,9000,0,0]})
	await play(pair,[],{"shop":{"open":false,"tab":tab([listing(1,20),listing(2,30)])},"funds":[8000,9000,0,0]})
	await pair.run({"wire":[Frames.frame(131,Direct.write("item_delta",[0,1,801,1,0,1,8,0]))]})
	pair.hide_all()
	await play(pair,[],{"tokens":{1:[tab([listing(3,5)])],2:[],3:[]}})
	pair.hide_all()
	await play(pair,[],{"stall":{"mode":"sell","data":{1:0,2:ME,3:"QA",4:"Gian",5:[good(701,ITEM,0)],6:{701:15},7:0,8:0}},"has_stall":true})
	pair.hide_all()
	var deal := {"open":true,"ticket":4,"confirmed":false,"name":"Bình","valid":true,"mine":[good(702,ITEM,0)],"theirs":[],
		"offer":10,"receive":50,"fixed":false,"other":false,"ready":false}
	await play(pair,[],{"trade":deal})
	await pair.run({"wire":[Frames.frame(131,Direct.write("item_delta",[0,1,801,1,0,1,7,0]))]})
	await play(pair,[],{"trade":{"open":false}})
	pair.hide_all()
	await play(pair,[],{"warehouse":{"open":true,"changed":true,"rows":[good(703,ITEM,0)],"silver":50}})
	for i in 4:
		await pair.run()
	pair.hide_all()
	await pair.run()
	await play(pair,[],{"rewards":["Nhận được kinh nghiệm",{"currency":1,"amount":50}]})

func check_forge(pair:Pair,stones:Array,sword:int):
	# Mỗi cửa sổ: mở, bỏ món vào, gửi, đóng.
	for pick in [["UIEnhance","enhance"],["UISignetEnhance","signet"],["UIEquipLevelUp","level_up"]]:
		await play(pair,[],{"windows":[{"open":true,"name":pick[0],"args":[]}]})
		var state:Dictionary = pair.tables.get(pick[1],[[{}],[]])[0].back()
		var shown:Dictionary = state.get("result",{}).get("view",{})
		if shown:
			var panel = pair.old.ui.get(pick[1])
			for id in [sword]+stones:
				panel.events.append({"op":pick[1]+"_item","action":"add","owner":ME,"id":id})
				await pair.run()
			panel.events.append({"action":"submit","owner":ME,"selection":pair.tables[pick[1]][0].back().result.view.get("selection")})
			await pair.run()
			panel.events.append({"action":"close"})
			await pair.run()
		else:
			pair.fail("không mở được "+pick[0])
		pair.hide_all()
		await pair.run()
	await play(pair,[],{"windows":[{"open":true,"name":"UICrystalStoneSynthesis","args":[]}]})
	for id in stones:
		var row:Dictionary = pair.old.crystals.stock.get(id,{1:0,2:0,10:0})
		await play(pair,[{"op":"crystals","action":"add","owner":ME,"mode":0,"id":id,"key":pair.old.crystals.identity(row)}],{},1)
	if pair.old.crystals.slots.size()!=stones.size():
		pair.fail("chưa đặt được huyền tinh")
	await play(pair,[{"op":"crystals","action":"payment","owner":ME,"mode":0,"bound":false}])
	pair.old.ui.crystals.send()
	await pair.run()
	await play(pair,[],{"forge_results":[{"command":50048,"clear":true}]})
	pair.hide_all()
	await pair.run()

func check_inputs(pair:Pair):
	await play(pair,[],{"windows":[{"open":true,"name":"submission","command":50078,"title":"Nộp","message":"Nộp thuốc","detail":"","required":true,"tag":"t"}]})
	var form = pair.old.ui.submission
	await play(pair,[{"op":"submission","action":"put","id":801,"submit_revision":form.revision}])
	await play(pair,[{"op":"submission","action":"put","id":5,"submit_revision":form.revision}])
	await play(pair,[{"op":"submission","action":"remove","id":0,"submit_revision":form.revision}])
	await play(pair,[{"op":"submission","action":"send","gift":false,"value":"","submit_revision":form.revision}])
	await play(pair,[{"op":"submission","action":"put","id":801,"submit_revision":form.revision}])
	await play(pair,[{"op":"submission","action":"send","gift":false,"value":"","submit_revision":form.revision}])
	pair.hide_all()
	await play(pair,[],{"windows":[{"open":true,"name":"UIGiftCode","args":[]}]})
	await play(pair,[{"op":"submission","action":"send","gift":true,"value":"","submit_revision":form.revision}])
	await play(pair,[{"op":"submission","action":"send","gift":true,"value":"ABC","submit_revision":form.revision}])
	pair.hide_all()
	await pair.run()

func check_crafting(pair:Pair):
	await play(pair,[{"op":"production","action":"open","id":0}],{"energy":[500,500]})
	await play(pair,[{"op":"production","action":"tab","id":1}])
	for pick in [["category","categories"],["kind","kinds"],["level","levels"]]:
		var choices:Dictionary = pair.tables.crafting[0].back().choices
		if choices.cards.is_empty() and choices[pick[1]]:
			await play(pair,[{"op":"production","action":pick[0],"id":choices[pick[1]].keys()[0]}])
	var cards:Array = pair.tables.crafting[0].back().choices.cards
	if cards:
		await play(pair,[{"op":"production","action":"select","id":cards[0].recipe}])
	else:
		pair.fail("không có công thức để thử "+str(pair.tables.crafting[0].back()))
	for action in ["once","all"]:
		await play(pair,[{"op":"production","action":action,"id":0}],{"production":[50058]},4)
	await play(pair,[],{"production":[50059]},4)
	for action in ["stop","close"]:
		await play(pair,[{"op":"production","action":action,"id":0}])
	pair.hide_all()

func member(name:String) -> Dictionary:
	return {"name":name,"level":40,"map":35,"x":1200,"y":1000,"hp":100,"max_hp":120,"portrait":1,"faction":1,"sex":0,
		"outfit":{1:-1,3:SWORD,0:-1,15:-1},"forge":3,"series":1}

func stats(points:int) -> Dictionary:
	var result := {}
	for i in range(1,17):
		result[i] = points+i
	result[17] = {}
	return result

func check_social(pair:Pair):
	await play(pair,[],{"profiles":[{1:stats(3),2:true}]})
	await play(pair,[],{"profiles":[{1:stats(2),2:false}]})
	pair.hide_all()
	await play(pair,[],{"profiles":[{1:stats(1),2:false}]})
	var other := {1:18,2:"Bình",3:0,4:1,5:40,27:[good(601,ITEM,0,3)]}
	await play(pair,[],{"people":[[111,other],[50055,18,1]]},4)
	pair.hide_all()
	await play(pair,[],{"team":{"id":4,"leader":ME,"tip":"","requests":[],"invite":{},"show_team":true,"members":{ME:member("QA"),
		18:member("Bình")}}},4)
	pair.hide_all()
	await play(pair,[],{"guild":{"donated":500,"rank":0,"family_rank":0,"silver":100}})
	pair.hide_all()
	await play(pair,[],{"mail":{"open":true,"selected":5,"detail":true,"letters":[{1:5,2:0,3:"Hệ thống",4:"Quà",5:"Nội dung",6:"",7:0,8:0,9:0,10:1,
		11:"",12:"",13:10,14:20,15:[good(1,ITEM,0)]}]}})
	pair.hide_all()

func check_events(pair:Pair):
	await play(pair,[],{"boards":[[50072,{"kind":0,"success":true,"enabled":[true,true,true,true],"storage":800,"stage":0,"pos":4,"bet":10}]]})
	await play(pair,[{"op":"shells","action":1,"bet":2}])
	await play(pair,[],{"boards":[[50072,{"kind":1,"success":true,"enabled":[true,true,true,true],"pos":7,"ms":300,"count":9,"stage":1,"storage":700,"first":true}]]},30)
	await play(pair,[{"op":"shells","action":3,"bet":2}])
	pair.hide_all()
	await play(pair,[],{"boards":[[50095,{"step":0,"rows":[[ITEM,2],[3141,1]]}]]})
	pair.hide_all()
	var prizes := range(28).map(func(i): return {1:ITEM,2:i+1,3:i%4})
	await play(pair,[],{"boards":[[50154,{1:prizes,2:-1,3:[0]}]]})
	await play(pair,[{"op":"draw","action":1,"method":1}])
	await play(pair,[],{"boards":[[50154,{1:prizes,2:5,3:[1]}]]},20)
	pair.hide_all()
	await play(pair,[],{"boards":[[50135,{"action":0,"key":"1_2_0_0_0","claim":false,"start":true,"left":3}]]})
	await play(pair,[],{"boards":[[50135,{"action":1,"key":"1_2_0_0_0","claim":true,"start":false,"left":2,"rounds":1,"stop":2}]]},40)
	pair.hide_all()
	await play(pair,[],{"bonus_updates":[{1:false,2:[{1:ITEM,2:1}]}]},3)
	for i in 2:
		var next:Dictionary = pair.old.ui.resource_bonus.state.next()
		if next:
			await play(pair,[next],{},3)
	await play(pair,[],{"bonus_updates":[null]},3)
	pair.hide_all()

# Mọi tin server tới trong một khung, để so thứ tự giữa các bảng và thứ tự lệnh so với tin.
func check_burst(pair:Pair):
	var deal := {"open":true,"ticket":5,"confirmed":false,"name":"Bình","valid":true,"mine":[good(702,ITEM,0)],"theirs":[],
		"offer":10,"receive":50,"fixed":false,"other":false,"ready":false}
	var prizes := range(28).map(func(i): return {1:ITEM,2:i+1,3:i%4})
	var all := {"profiles":[{1:stats(5),2:false}],"people":[[111,{1:18,2:"Bình",3:0,4:1,5:40,27:[good(601,ITEM,0,3)]}]],
		"team":{"id":4,"leader":ME,"tip":"","requests":[],"invite":{},"show_team":true,"members":{ME:member("QA"),18:member("Bình")}},
		"guild":{"donated":600,"rank":0,"family_rank":0,"silver":120},"trade":deal,"funds":[7000,9000,0,0],
		"mail":{"open":true,"selected":0,"detail":false,"letters":[]},
		"shop":{"open":true,"tab":tab([listing(1,20),listing(2,30)])},"tokens":{1:[tab([listing(3,5)])],2:[],3:[]},
		"stall":{"mode":"sell","data":{1:0,2:ME,3:"QA",4:"Gian",5:[good(701,ITEM,0)],6:{701:15},7:0,8:0}},
		"warehouse":{"open":true,"changed":true,"rows":[good(703,ITEM,0)],"silver":60},"rewards":["Nhận được kinh nghiệm"],
		"windows":[{"open":true,"name":"UIEnhance","args":[]},{"open":true,"name":"submission","command":50078,"title":"Nộp","message":"Nộp thuốc",
			"detail":"","required":true,"tag":"t"}],
		"boards":[[50095,{"step":0,"rows":[[ITEM,2],[3141,1]]}],[50154,{1:prizes,2:-1,3:[0]}],
			[50135,{"action":0,"key":"1_2_0_0_0","claim":false,"start":true,"left":3}],
			[50072,{"kind":0,"success":true,"enabled":[true,true,true,true],"storage":800,"stage":0,"pos":4,"bet":10}]]}
	# Nút túi phải đang hiện thì main.gd mới mở túi.
	pair.old.ui.bottom.select(true,true)
	pair.old.ui.bottom.available = true
	pair.widest = 0
	await play(pair,[{"op":"open_bag"},{"op":"sit"},{"op":"profile"},{"op":"tree","action":"open","index":0},{"op":"settings"}],all,6)
	if pair.widest<12:
		pair.fail("khung dồn chỉ có %d bảng"%pair.widest)
	pair.hide_all()
	await play(pair,[],{"trade":{"open":false}})
	pair.hide_all()

# Bấm nút tự đánh, để chạy, rồi tắt. Lần sau cầm đao.
func check_fight(pair:Pair):
	var answered := 0
	var answers := [Frames.frame(45009,"081310be07188c07".hex_decode()),Frames.frame(45010,Proto.encode("g2_c_use_skill",{1:ME,2:4,3:1,4:960,5:960}))]
	for armed in [false,true]:
		# Đứng cạnh đám quái.
		for field in [pair.old.game,pair.game.field]:
			field.interrupt_activity()
			field.hero = Vector2(960,960)
		if armed:
			await pair.run({"wire":[Frames.frame(131,Direct.write("item_delta",[0,1,820,3,0,1,-1,0]))]})
		for on in [true,false]:
			pair.old.handle_skill_button({"mode":7})
			pair.game.simulation().skills.handle("auto_fight",{"mode":"" if pair.game.field.fighting_task() else "train"})
			for i in 80 if on else 5:
				# Server trả lời lần ra chiêu của khung trước.
				var casts:int = pair.orders[0].filter(func(row): return row[0]=="cast").size()
				await pair.run({"wire":answers if casts>answered else []})
				answered = casts

func check_leave(pair:Pair):
	# Hết máu, hồi sinh, rồi sang map khác và quay lại.
	pair.each(func(one): one.driver.character[16] = 0)
	for i in 5:
		await pair.run()
	await play(pair,[],{"revival":{"text":"Hồi sinh","close":true}})
	pair.each(func(one): one.driver.character[16] = 200)
	for i in 5:
		await pair.run()
	pair.hide_all()
	pair.each(func(one): one.phase = "loading_region")
	for i in 3:
		await pair.run({"extra":{"loading":{"name":""}}})
	pair.each(func(one): one.phase = "playing")
	await pair.run({"region":region()})
	for i in 12:
		await pair.run()

# Người xem: bảng mở tại chỗ từ dữ liệu của bot, không lệnh nào ra.
func check_watch(assets:Dictionary) -> Pair:
	var pair := Pair.new(self,assets,true)
	await enter(pair,role())
	pair.always = {"spectator":{"name":"QA","ended":"","detail":"","attributes":stats(1),"rejoining":false,"loading":{}}}
	for bytes in wire():
		await pair.run({"wire":[bytes]})
	pair.old.ui.bottom.switch()
	await pair.run()
	var goods:Array = pair.old.infra.connection.driver.character[27]
	for intent in [{"op":"open_bag"},{"op":"inspect_item","row":goods[0],"shop":{"currency":0},"actions":[{"label":"Bán","intent":{}}]},
			{"op":"profile"},{"op":"tree","action":"open","index":0},{"op":"tree","action":"tab","index":1},
			{"op":"tree","action":"info","index":0},{"op":"tree","action":"more","index":0},{"op":"tree","action":"close","index":0},
			{"op":"book"},{"op":"agenda","day":0},{"op":"settings"}]:
		await play(pair,[intent])
	pair.hide_all()
	await tap(pair,root.get_visible_rect().size*0.6)
	for panel in ["bag","item","profile","skills","book","agenda","settings"]:
		if pair.tables.get(panel,[[],[]])[1].is_empty():
			pair.fail("người xem không mở được "+panel)
	pair.compare()
	# Thao tác của người chơi lọt vào module cũng không thành lệnh. flow đã chặn trước nên main.gd không có câu báo.
	for op in ["mount","jump","sit"]:
		pair.game.controls().handle(op,{})
	await pair.run()
	pair.tables.erase("notice")
	if pair.orders[0] or pair.orders[1]:
		pair.fail("người xem gửi lệnh %s"%[pair.orders])
	return pair

# Mỗi thao tác có đúng một phần nhận, và không trường nào của Frame bị trùng tên khi trải phẳng.
func check_wiring():
	var owned := []
	for name in ["travel","skill","target","bag","forge","hero","event","guide","dojo"]:
		var body := FileAccess.get_file_as_string("res://src/game/%s_desk.gd"%name).get_slice("func handle(",1).get_slice("\nfunc ",0)
		for line in body.split("\n"):
			if line.begins_with("\t\t\"") and line.ends_with(":"):
				for op in line.strip_edges().trim_suffix(":").split(","):
					owned.append(op.strip_edges().trim_prefix("\"").trim_suffix("\""))
	var known := Game.Controls.HANDLES.duplicate()
	owned.sort()
	known.sort()
	assert(owned==known,str(owned))
	var names := load("res://src/game/desk.gd").fields().map(func(pair): return pair[0]) as Array
	for name in names:
		assert(names.count(name)==1,name)

# Nhật ký chuyển map chỉ bật khi được gọi.
func check_portal_log():
	var game := Game.make()
	assert(not game.field.trip.itinerary.diagnostics)
	game.trace_portals()
	assert(game.field.trip.itinerary.diagnostics)
	game.free()

func start():
	# Chưa in chữ báo đạt ở đây: hết giờ giữa chừng thì lượt quét phải thấy đỏ.
	check_portal_log()
	check_wiring()
	var base := ProjectSettings.globalize_path("res://../out/http/v2")
	if not FileAccess.file_exists(base+"/world.zip"):
		print("PASS game module, bỏ qua phần chơi thử vì thiếu gói nội dung")
		quit()
		return
	var loader := Loader.new()
	var assets:Dictionary = await loader.load_set(base+"/world.zip",base+"/actors.zip",{"percent":0})
	var good:bool = await attempt("người chơi",func(): return await check_play(assets))
	good = await attempt("người xem",func(): return await check_watch(assets)) and good
	await process_frame
	if good:
		print("PASS game module cho cùng lệnh, bảng và cảnh với app/main.gd")
	quit(0 if good else 1)

# Lệch mà không khung nào trễ nhịp là lệch thật, báo ngay. Có khung trễ thì chơi lại từ đầu; lệch thật sẽ lệch mọi lần.
func attempt(name:String,play_once:Callable) -> bool:
	for turn in ATTEMPTS:
		var pair:Pair = await play_once.call()
		pair.compare()
		var good:bool = pair.problems.is_empty()
		var again:bool = not good and pair.late>0 and turn<ATTEMPTS-1
		if again:
			print("%s: chơi lại, %d khung trễ nhịp. %s"%[name,pair.late,pair.problems[0].left(1200)])
		else:
			report(name,pair)
		pair.finish()
		if not again:
			return good
	return false

func check_play(assets:Dictionary) -> Pair:
	var pair := Pair.new(self,assets)
	await enter(pair,role())
	await check_walk(pair)
	await check_basic(pair)
	await check_bag(pair)
	await check_skills(pair)
	await check_travel(pair)
	await check_quests(pair)
	await check_people(pair)
	# Chuyến đi còn dở thỉnh thoảng tự nhích một bước theo giờ máy, chen vào giữa các lệnh sau.
	for field in [pair.old.game,pair.game.field]:
		field.interrupt_activity()
	await check_trade(pair)
	await check_forge(pair,[810,811,812],820)
	await check_inputs(pair)
	await check_crafting(pair)
	await check_social(pair)
	await check_events(pair)
	await check_burst(pair)
	pair.pace = 3
	await check_fight(pair)
	pair.pace = 1
	await check_leave(pair)
	if not pair.orders[0].any(func(row): return row[0]=="cast"):
		pair.fail("chưa ra chiêu lần nào")
	return pair

func report(name:String,pair:Pair):
	for text in pair.problems:
		printerr("SCRIPT ERROR: ",name,": ",text.left(1500))
	var ops := {}
	for row in pair.orders[0]:
		ops[row[0]] = ops.get(row[0],0)+1
	var counts := {}
	for panel in pair.tables:
		counts[panel] = pair.tables[panel][0].size()
	print("%s: %d khung, nhiều nhất %d bảng một khung, %d khung trễ nhịp, lệnh %s, bảng %s"%[name,pair.tick,pair.widest,pair.late,ops,counts])
