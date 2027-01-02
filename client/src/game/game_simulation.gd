# Một khung hình của game. step() chạy các phần theo một thứ tự cố định: thứ tự này quyết định thứ tự lệnh
# gửi server và thứ tự bảng đổi, nên không đổi chỗ khi chưa so lại bằng scripts/test_game_module.gd.
extends "contract/simulation.gd"

const Desk = preload("desk.gd")
const RoleHeaders = preload("role_headers.gd")
const Radar = preload("radar.gd")
const Load = preload("contract/load.gd")
const Camera = preload("camera/module.gd")

# Phase có cảnh để vẽ. Vào map, tạo nhân vật và lỗi nhân vật giữ nguyên cái đang có.
const SCENE_PHASES := ["playing","entering","loading_region","disconnected","reconnecting"]
const KEEP_SCENE := ["creating","entering","role_error"]

var desk:Desk
var field
var camera:Camera.Camera
var travel
var skills
var targets
var bag
var forge
var hero
var events
var guide
var dojo
var scenery
var entry = preload("entry_gate.gd").new()
var scene_shown := false
var next_region := {}
# Bảng hồi sinh đang hiện: server mở, hoặc tự hiện khi hết máu.
var revival_open := false
# Mở bằng kênh xem bot. Ai đang giữ nhân vật thì theo Frame.watch.grip từng khung (KiemTheMobile#295).
var spectator := false
var input
# Bảng xem tại chỗ được thì giữ lại khi trả nhân vật cho bot.
const LOCAL_PANELS := ["bag","profile","skills","item","book","agenda","settings","local_map","world_map"]
var progress := {}
var wanted := Wanted.new()

func open(assets:Data.Assets):
	# field gộp trang phục tải thêm vào clips, nên giữ bảng riêng. Các bảng khác chỉ đọc.
	field.open({"spells":assets.spells,"effects":assets.effects,"symbols":assets.symbols,"items":assets.items,
		"upgrades":assets.upgrades,"icons":assets.icons,"drop_pivots":assets.drop_pivots,"journal":assets.journal,
		"tables":assets.tables,"visuals":assets.visuals,"travel":assets.travel,"textures":assets.textures,
		"clips":assets.clips.duplicate()})
	guide.open(assets.guides)
	desk.opened = true

func change_region(region:Dictionary):
	next_region = region

func step(delta:float,frame:Data.Frame,surface:Surface) -> Wanted:
	desk.surface = surface
	events.advance(delta)
	answer()
	desk.read(frame)
	if spectator:
		follow_grip(frame.watch.grip)
	receive(surface)
	if desk.phase!=desk.session.phase:
		change_phase()
	field.visible = scene_shown
	camera.configure(field.display[14] if desk.playing() else 0)
	refresh_bags()
	travel.show_dialog()
	var session := desk.session
	var ready:bool = desk.playing() and entry.started<0
	if ready and not desk.watching:
		use_portal(delta)
	live(delta,ready)
	targets.visit_picked()
	if desk.playing():
		targets.scan(delta)
	else:
		targets.lose()
	targets.approach()
	progress = field.gathering.update(session.progress,delta) if desk.playing() else {}
	for effect in session.levels:
		field.magic.decorate(session.local_id,effect,session.rate)
	travel.quest_news()
	if desk.playing():
		fight(delta)
	reply()
	windows(delta)
	walk(ready)
	move(delta,surface)
	dojo.advance(delta,ready and not revival_open)
	guide.advance(delta,ready and not revival_open,forge.bench())
	wanted.bare = scenery.update(wanted.bare_shown)
	return wanted

func hold(watching:bool):
	desk.watching = watching
	field.spectating = watching

# Được giao thì chơi ngay trong khung này; mất quyền thì bỏ mọi việc đang làm dở. Không dựng lại cảnh.
func follow_grip(grip:Data.Watch.Grip):
	var watching:bool = grip!=Data.Watch.Grip.MINE
	if watching==desk.watching:
		return
	hold(watching)
	if not desk.opened:
		return
	field.interrupt_activity()
	desk.intents.clear()
	desk.orders.clear()
	targets.drop()
	skills.quick_events.clear()
	revival_open = false
	if watching:
		targets.forget_npc()
		input.release_all()
		for panel in desk.surface.panels:
			if panel not in LOCAL_PANELS:
				desk.close(panel)

# Thao tác của người chơi chạy trước tin mới của server.
func answer():
	var pending := desk.intents
	desk.intents = []
	for intent in pending:
		for part in [dojo,travel,skills,targets,bag,forge,hero,events,guide]:
			if part.handle(intent[0],intent[1]):
				break

func receive(surface:Surface):
	var session := desk.session
	field.own_hits.calm = surface.calm
	field.warnings.calm = surface.calm
	field.warnings.zones = session.zones
	if desk.phase=="playing" and not desk.playing():
		forge.leave()
	if session.phase not in ["playing","loading_region"] and desk.phase in ["playing","loading_region"]:
		events.cancel_bonus()
	if desk.playing():
		events.bonuses()
	desk.server_ms = session.now
	field.pk_value = session.pk_value
	field.nearby_ids = session.nearby
	skills.own_boxes()
	desk.options = session.auto_config
	desk.context = {"aura":session.aura_key if session.aura_key else "-1_0","learned":session.learned,"faction":session.faction,
		"route":session.route,"points":session.points,"standing":session.standing,"wealth":session.wealth,
		"level":session.vitals.get("level",0)}
	skills.watch_tree()
	if desk.playing() and session.shortcuts is String and field.shortcuts!=session.shortcuts:
		field.shortcuts = session.shortcuts
		field.refresh_shortcuts()
	if desk.playing() and session.revival:
		revival_open = not session.revival.has("close")
		if revival_open:
			field.interrupt_activity()
	wanted.entrance = {}
	if session.phase in ["loading_region","entering"] and session.loading.has("region"):
		wanted.entrance = field.terrain.entrance(session.loading.region,session.loading.spawn,
			surface.view,field.display[2])

func change_phase():
	var session := desk.session
	desk.phase = session.phase
	entry.cancel()
	if session.phase in ["playing","lost"]:
		field.change_region(next_region)
		next_region = {}
	if session.phase not in KEEP_SCENE:
		scene_shown = session.phase in SCENE_PHASES
	field.session(session)
	if desk.playing():
		entry.begin(Time.get_ticks_msec())
		skills.restore_aura()
	else:
		revival_open = false
		hero.forget()
		targets.reset()
	desk.entering = entry.started>=0
	travel.show_lock()

func refresh_bags():
	if desk.playing():
		bag.money()
	bag.hints()
	if bag.receive():
		forge.refresh_submission()
	bag.warehouse()

func use_portal(delta:float):
	var gate:Dictionary = field.portal(delta,desk.session.vitals.get("level",0))
	if gate.has("warning"):
		desk.notice(gate.warning)
	elif gate:
		desk.order("portal",gate)

func live(delta:float,ready:bool):
	var session := desk.session
	field.alive = session.vitals.get("values",[0])[0]>0
	field.render_rate = session.rate
	field.steer(session.vitals,session.steering,session)
	if desk.playing():
		field.begin_actor_frame(delta)
	if ready and not desk.watching and field.display_queue.due(field.local_actor) and session.revival.is_empty() and session.vitals.has("values"):
		if field.alive:
			revival_open = false
		elif not revival_open and field.tables.maps.has(str(field.map_id)):
			revival_open = true
			field.interrupt_activity()
	field.loot.selling = session.has_stall
	field.stalls(session.nearby,session.own_stall)

func fight(delta:float):
	var session := desk.session
	var answer:Dictionary = field.receive_casts(session)
	# Người xem chỉ vẽ bot và cảnh của nó, tự đánh là việc của bot.
	if desk.watching:
		field.creature_step(session,delta)
		return
	desk.notice(answer.get("warning",""))
	var now := Time.get_ticks_msec()
	var assist:Dictionary = field.camp_support(session,now)
	desk.notice(assist.get("notice",""))
	if assist.has("wine"):
		desk.order("use_items",{"ids":[assist.wine]})
	var support:Dictionary = field.prepare_support(session,now)
	if support.has("skill"):
		desk.order("cast",support)
	elif support.has("warning"):
		desk.notice(support.warning)
	for id in assist.invite:
		desk.order("team",{"action":"invite","other":id})
	var auto:Dictionary = field.quest_action(session,now)
	desk.quest_feedback(auto)
	if field.merchant.announce(Time.get_ticks_msec()):
		desk.notice("Đang thực hiện bán đồ")
	if auto.has("sell"):
		desk.order("sell",auto)
	if auto.get("sort",false):
		desk.order("sort_bag",{"automatic":true})
	desk.notice(auto.get("notice",""))
	if auto.has("dismount"):
		desk.order("mount")
	elif auto.has("path"):
		desk.move(auto)
	elif auto.has("take"):
		desk.order("take",auto)
	elif auto.has("collect"):
		desk.order("collect",auto)
	elif auto.has("goal"):
		desk.order("travel",auto)
	elif auto.has("warning"):
		desk.notice(auto.warning)
	field.creature_step(session,delta)
	skills.advance_buttons(delta)
	targets.pick.tick(field,session.monsters,delta)
	var strike:Dictionary = {} if support or auto else field.attack_step(session)
	for text in field.aid.drain():
		desk.notice(text)
	if strike.has("dismount"):
		desk.order("mount")
	elif strike.has("warning"):
		desk.notice(strike.warning)
	elif strike.has("path"):
		desk.move(strike)
	elif strike.has("skill"):
		desk.order("cast",strike)

# Bảng server vừa trả lời.
func reply():
	hero.team()
	bag.trade()
	bag.stall()
	if desk.playing():
		skills.refresh_auto()
	bag.shops()
	hero.guild()
	hero.mail()
	hero.inspections()
	events.receive()

func windows(delta:float):
	var session := desk.session
	if not desk.playing():
		forge.close_windows()
		return
	forge.windows()
	field.title = session.name
	for id in session.nearby:
		if field.players.has(id):
			field.players[id].title = session.nearby[id].get(2,field.players[id].title)
	forge.craft(delta)
	hero.receive_profile()

func walk(ready:bool):
	var session := desk.session
	field.speed = session.speed
	if desk.playing() and field.ground.pending and not desk.watching:
		targets.walk()
	if not desk.watching and (session.phase=="loading_region" or ready):
		var route:Dictionary = field.progress(session.rejection)
		desk.quest_feedback(route)
		travel.advance(route)
	if desk.playing():
		if field.riding!=session.riding:
			field.ride(session.riding,Time.get_ticks_msec())
		field.loot.selling = session.has_stall
		desk.notice(field.joystick_notice())

func move(delta:float,surface:Surface):
	var session := desk.session
	var active:bool = desk.playing() and not desk.watching
	wanted.ids = field.advance(delta,surface.trial,surface.margin)
	if active:
		desk.order("location",{"point":field.hero})
		skills.use_medicine()
		targets.reach_vendor()
	else:
		skills.rest()
	var packet:Dictionary = field.take_movement()
	if packet:
		desk.move(packet)
	ask()
	field.loot.selling = session.has_stall
	targets.approach_nearest()
	if not desk.watching:
		arrive()
	wanted.map_id = field.map_id
	wanted.slots = field.terrain.slots()
	wanted.margin = field.state.get("margin_tiles",[])

# Hình còn thiếu của cảnh.
func ask():
	var spell:Dictionary = field.magic.take()
	if spell:
		desk.ask(Load.Kind.SPELL,spell)
	hero.pose()
	var layers:Dictionary = field.wardrobe.take()
	if layers:
		desk.ask(Load.Kind.LAYERS,layers)
	var actor:Dictionary = field.actor_request(desk.session.population)
	if actor:
		desk.ask(Load.Kind.ACTOR,actor)

func arrive():
	var arrived:Dictionary = field.arrival(Time.get_ticks_msec(),desk.session.has_stall)
	if arrived.has("path"):
		desk.move(arrived)
	elif arrived.has("warning"):
		desk.notice(arrived.warning)
	if arrived.has("npc"):
		desk.order("talk",arrived)

func draw(tiles:Dictionary) -> Scene:
	var session := desk.session
	var playing := desk.playing()
	var stage = field.stage
	field.terrain.render(tiles)
	stage.animate(field.elapsed,field.display)
	scenery.dress(field.state,wanted.bare_shown)
	stage.render(field.state)
	# Bản riêng ở lớp ngoài, các danh sách bên trong dùng chung với cảnh.
	var state:Dictionary = field.state.duplicate()
	# ui giữ bảng này qua lúc rời map, không để nó giữ luôn hình cây.
	state.erase("scenery")
	state.role_status = field.background.samples
	state.voice_owner = field.background.samples.get(field.local_actor,{}).get("serial",0)
	state.skill_sounds = field.magic.sounds
	state.voices = stage.sounds(state.elapsed)
	state.progress = progress
	state.bar = skills.judge(field.quick_slots(session.learned,session.now)) if playing else []
	state.aura = field.quick_aura(desk.context.aura) if playing else {}
	skills.bar = state.bar
	skills.aura = state.aura
	state.directional = field.skill_buttons.directional
	state.skill_mode = field.combat_indicator()
	state.effects = field.update_effects(session.effect_events,session.now) if playing else []
	state.vitals = session.vitals
	if session.vitals:
		state.portrait = hero.portrait()
		state.element_icon = hero.element_icon()
	state.tasks = dojo.tasks(field.tracked) if playing else []
	var scene := Scene.new()
	var rules:Dictionary = field.tables.get("rules",{}).get(str(field.map_id),{})
	var maps:Dictionary = field.tables.get("maps",{}).get(str(field.map_id),{})
	scene.role_rows = RoleHeaders.project(state,session,field.tables.get("titles",{}),rules.get("AllowPK",false),
		field.tables.get("offices",[]),field.tables.get("mantles",[]))
	# Cảnh vẽ ở cuối khung nên vẫn kịp dời hình trong field.state.
	field.magic.clear_labels(state.auras,scene.role_rows,desk.surface.label_heights,state.origin,state.focus,state.zoom)
	scene.radar = Radar.project(state,session,stage.gates(),maps.get("ShowMiniMap",false),rules.get("AllowPK",false),field.creatures)
	state.radar_debug = scene.radar.get("world_position","")
	scene.state = state
	scene.muted = field.frozen
	scene.can_act = field.alive and field.conditions.action_allowed()
	scene.generation = stage.generation()
	scene.actors = stage.onscreen()
	scene.clips = stage.clips()
	scene.vendors = field.vendors
	scene.own_stall = field.own_stall
	scene.map_tiles = field.terrain.tiles()
	scene.map_positions = field.terrain.positions()
	scene.map_props = scenery.on_map(field.state) if maps.get("ShowMiniMap",false) else []
	scene.path = field.motion.path
	if field.online and maps.get("ShowMiniMap",false):
		scene.map_point = state.get("map_point")
	scene.target_role = field.relations.target
	if playing and not field.frozen and not field.relations.target:
		scene.target_monster = maxi(0,field.casting.selected)
	scene.talk_target = targets.shortcut.target
	scene.quick_items = skills.quick
	scene.finding_path = playing and field.finding_path()
	scene.fighting = playing and field.combat_indicator()!=0
	if playing and entry.started>=0:
		reveal()
	desk.entering = entry.started>=0
	scene.entering = desk.entering
	scene.cue = guide.cue
	scene.dojo = dojo.seen if playing else null
	scene.guide_off = guide.off()
	scene.entry_blocker = entry.blocker if desk.entering else ""
	return scene

func reveal():
	var now := Time.get_ticks_msec()
	var waited:int = now-entry.started
	if field.entry_ready(entry,now,desk.session.monsters,desk.session.pending_monsters):
		print("MAP_PRESENTED map=",field.map_id," wait_ms=",waited)

func snapshot() -> Snapshot:
	var data:Dictionary = field.snapshot()
	var result := Snapshot.new()
	result.online = field.online
	result.map_id = field.map_id
	result.hero = data.hero
	result.facing = data.facing
	result.action = data.action
	result.armed = data.armed
	result.striking = data.striking
	result.intent = data.intent
	result.owner = data.owner
	return result
