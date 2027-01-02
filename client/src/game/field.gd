extends Node2D
var tasks = preload("tasks.gd").new()
var tracked := []
var tracker_level := -1
var tracker_map := -1
var inventory = preload("inventory.gd").new()
var capacity := 0
var camera = preload("follow.gd").new()
var rating = preload("item_details.gd").new()
var items := {}
var symbols := {}
const Quick = preload("quickbar.gd")
var hits = preload("hits.gd").new()
var own_hits := preload("own_hits.gd").new()
var heal_ring := preload("heal_ring.gd").new()
var flush := preload("hurt_flush.gd").new()
var warnings := preload("strike_warning.gd").new()
var sway := Vector2.ZERO                                     # khung đang vẽ lệch bao nhiêu px vì rung
var magic = preload("magic.gd").new()
var offices := preload("office_marks.gd").new()
var local_actor := -1
var leader := preload("leader.gd").new()
var skill_timing = preload("skill_timing.gd").new()
var auto_target = preload("auto_target.gd").new()
var skill_buttons = preload("skill_buttons.gd").new()
var casting = preload("quest_casting.gd").new()
var unmet := {}                # chiêu -> lượt giữ nút đã báo không có mục tiêu
var shortcuts := ""
# Mười chiêu đang có tác dụng, ô trống và đòn đánh thường đã thay theo vũ khí. Vòng nút và bảng Thiết Lập Kỹ Năng cùng đọc ở đây.
var bar := []
# Mười chiêu làm gốc cho lần gửi sau. Khác bar ở chỗ vừa gán xong thì giữ đúng chuỗi đã gửi (KiemTheMobile#480).
var sent_bar := []
var spells:RefCounted
var effect_tables := {}
var effects = preload("effects.gd").new()
var upgrades := {}
var icons := {}
var journal := {}
var tables:Dictionary
const Presentation = preload("presentation.gd")
var elements := {}
var glow := {}
var cue := ""
var visuals:Dictionary
# Nhóm nơi đến trong bảng nối map: mã nhóm -> tên và các map.
var destinations := {}
var aid = preload("aid.gd").new()
var merchant = preload("merchant.gd").new()
const World = preload("world/module.gd")
var trip := World.make_trip()
# 0 until the server names a map and its pack has been loaded.
var map_id := 0
const MapPoints = preload("map_points.gd")
var markers := {}
var terrain := World.make()
const Stage = preload("stage/module.gd")
var water := World.make_water()
var stage := Stage.make()
var air := Stage.make_air()
# NPC, điểm hái và vùng: ẩn hiện theo vùng khuất.
var resident_opacity := preload("resident_opacity.gd").new()
var pad = preload("pad.gd").new()
var hero := Vector2(7800,3400)
var female := false
const Conditions = preload("core_conditions.gd")
const CharacterPose = preload("character_pose.gd")
var leader_pose := CharacterPose.new()
const RoleAction = preload("character_action.gd")
var leader_action := RoleAction.new()
var background := preload("character_background.gd").new()
const CharacterTravel = preload("character_travel.gd")
var render_rate := 0.0
var posture := CharacterTravel.new()
var conditions = Conditions.new()
var riding := false
const RIDE_WAIT := 15000                                     # server chỉ cho lên hoặc xuống ngựa sau lần đổi trước 15 giây (KiemThe/KTGlobal.cs TickHorseStateChange)
const RIDE_RETRY := 5000                                     # xin xuống mà vẫn còn trên ngựa (đang bị khống chế) thì xin lại sau chừng này
var ride_ready := 0                                          # từ lúc này tự đánh được xin xuống ngựa
var suit := {}
var last_outfit := ""
var outfit_pose := ""
# The leader's own outfit is still loading and nothing worn can stand in for it.
var outfit_missing := false
var outfit_cycle := 0
var portrait := "Male_1"
var armed := true
var striking := false
var action := ""
var age := 0.0
var elapsed := 0.0
var glow_elapsed := 0.0
var clips := {}
var base_clips := {}
var title := "Thiếu hiệp"
var pad_margin := 0.0
const Motion = preload("motion.gd")
const Gates = preload("gates.gd")
var gates = Gates.new()
var lock_move := false
var previous_refusal := ""
var motion = Motion.new()
var online := false
var speed := 0
var alive := false
var frozen := false
var state := {}
# Chế độ khán giả: hero là bot đang được xem. Nhập liệu, chạm và click không
# điều khiển được nhân vật. Chuyển động chỉ đến từ khung của bot.
var spectating := false
const SPECTATOR_DRIFT := 160.0

func _ready():
	add_child(terrain)
	add_child(water)
	add_child(warnings)
	add_child(stage)
	add_child(air)

func open(data:Dictionary):
	spells = preload("spells.gd").new(data.spells)
	effect_tables = data.effects
	symbols = data.symbols
	effects.symbols = symbols
	items = data.items
	upgrades = data.upgrades
	inventory.set_recipes(upgrades.recipes)
	rating.setup(upgrades)
	rating.lend(spells)
	icons = data.icons
	drop_pivots = data.get("drop_pivots",{})
	journal = data.journal
	tables = data.tables
	visuals = data.visuals
	elements = Presentation.elements(visuals.elements)
	trip.configure(data.travel)
	destinations = data.travel.get("groups",{})
	clips = data.clips
	base_clips = clips.duplicate()
	stage.load_art(data.textures,clips,base_clips)
	step(0.0)

func equip(data:Dictionary):
	clips.merge(data.clips,true)
	stage.add_textures(data.textures)
	armed = false
	striking = false
	age = 0
	step(0.0)

var drop_pivots := {}
var loot = preload("loot.gd").new()
var drops := {}
var camp = preload("camp.gd").new()
var supplies = preload("consumables.gd").new()
const Display = preload("display.gd")
var display := Display.load_values("",OS.get_name()=="Android")

var display_queue = preload("display_queue.gd").new()
var bot_headers := {}
var residents := {}

func apply_display(values:Array):
	display_queue.start(display,players,bot_headers,creatures,residents,online and local_actor>0,fallen)
	display = values

func display_text() -> String:
	return Display.encode(display)

var combat = preload("combat_run.gd").new()
var train_skills := []
var duel_skills := []
const Automation = preload("automation.gd")

var auto_role_load := -1

func restore_auto(data:Dictionary):
	# A map transfer keeps applied slots. Only fresh role data or an explicit
	# panel save can replace them, even if the live picker lists changed.
	if data.phase=="loading_region":
		return
	var revision:int = data.get("auto_role_load",0)
	if data.phase=="playing" and auto_role_load==revision:
		return
	auto_role_load = -1
	train_skills = []
	duel_skills = []
	if data.phase=="playing" and spells and data.get("auto_config"):
		train_skills = Automation.selections(data.auto_config[3][4],data.learned,spells.data.skills)
		duel_skills = Automation.selections(data.auto_config[1][11],data.learned,spells.data.skills)
		auto_role_load = revision

var scene_marks := preload("scene_marks.gd").new()

# Tự đánh đang bật lúc rớt mạng, giữ tới khi nối lại xong (KiemTheMobile#441).
const REJOINING := ["disconnected","reconnecting","loading_region","entering"]
var halted := {}

# Trả loại tự đánh phải bật lại ở phase này, 0 là không.
func rejoin(data:Dictionary) -> int:
	if online and data.phase in ["disconnected","reconnecting"]:
		halted = {"role":local_actor,"map":map_id,"mode":0 if merchant.active else skill_buttons.mode}
	if data.phase in REJOINING:
		return 0
	var last := halted
	halted = {}
	if not last or data.phase!="playing" or last.role!=data.local_id or last.map!=map_id:
		return 0
	return last.mode if data.get("vitals",{}).get("values",[0])[0]>0 else 0

func session(data:Dictionary):
	var fight := rejoin(data)
	scene_marks.clear()
	appearance_changes.clear()
	if not merchant.active and (data.phase!="playing" or (combat.mode and combat.region!=map_id)):
		skill_buttons.mode = 0
		if reached and objective.get("type") in ["monster","gather"]:
			reached = 0
			clear_hunt()
	combat.reset()
	auto_target.reset()
	previous_refusal = ""
	if data.phase in ["guest","roster","disconnected"]:
		lock_move = false
		skill_buttons.reset()
	display_queue.reset()
	bot_headers = {}
	residents = {}
	role_touches.clear()
	ground.reset()
	pad.clear_motion()
	display = Display.load_values(data.get("display","") if data.get("display") else "",OS.get_name()=="Android")
	restore_auto(data)
	gathering.clear()
	loot = preload("loot.gd").new()
	drops = {}
	camp = preload("camp.gd").new()
	casting.reset()
	hits.clear()
	own_hits.clear()
	magic.clear()
	offices.ranks.clear()
	leader_action.reset()
	online = data.phase=="playing"
	ground.playback = {"age":0.0}
	local_actor = data.get("local_id",-1) if online else -1
	leader.reset()
	if data.phase=="loading_region":
		trip.entering(data.get("local_id",0),Time.get_ticks_msec()/1000.0)
	elif online:
		tracker_map = -1
		trip.entered(map_id,data.get("local_id",0),Time.get_ticks_msec()/1000.0)
	if data.phase in ["disconnected","reconnecting","lost","guest","authenticating"]:
		merchant.stop()
		aid = preload("aid.gd").new()
		trip.stop()
		reached = 0
		objective = {}
		shortcuts = ""
		bar.clear()
		sent_bar.clear()
		effects.reset()
		inventory.load_role(null)
		capacity = 0
		tasks.start({},[],[])
		tracked = []
	seeking = 0
	motion.cancel()
	for group in [players,creatures,fallen]:
		for actor in group.values():
			if actor.has("posture"):
				actor.posture.stop_trail()
			if actor.has("motion"):
				actor.motion.cancel()
	players.clear()
	vendors.clear()
	own_stall = ""
	relations.target = 0
	other_actions.clear()
	sprite_index.clear()
	if data.phase in ["loading_region","playing"]:
		wardrobe.cancel()
	else:
		wardrobe.reset()
	conditions = Conditions.new()
	leader_pose.reset()
	background.reset()
	stage.release()
	posture.cancel()
	suit = {}
	strike_poses = []
	last_outfit = ""
	gates = Gates.new()
	motion = Motion.new()
	motion.facing = data.get("direction",0)
	creatures.clear()
	fallen.clear()
	camera.reset()
	stage.enter(data.phase=="playing",markers.get("portal",[]),tables.get("maps"))
	resident_opacity.replace([],Time.get_ticks_msec())
	resident_opacity.changes.clear()
	frozen = data.phase in ["disconnected","reconnecting","lost","entering","authenticating","servers","roster","creation","loading_villages","loading_region"]
	if data.phase=="playing":
		female = data.get("vitals",{}).get("sex",0)==1
		riding = data.get("riding",false)
		inventory.load_role(data.get("goods"))
		capacity = data.get("capacity",0)
		shortcuts = data.get("shortcuts","")
		refresh_shortcuts()
		terrain.reset_window()
		place_leader(data.spawn,motion.facing,data)
		title = data.name
		if fight:
			set_combat(fight)

func place_leader(point:Vector2,direction:int,data:Dictionary):
	hero = point
	leader.reset()
	motion.facing = direction
	pad.octant = posmod(direction,8)
	striking = false
	age = 0
	action = ""
	skill_timing.action_end = -1
	camera.reset()
	if spells:
		leader.restore_buffs(local_actor,data,spells.data.skills,effect_tables.icons,effects,magic)

func revive_leader(event:Dictionary,data:Dictionary):
	seeking = 0
	vendor = 0
	motion.cancel()
	motion.held = false
	casting.reset()
	ground.reset()
	pad.clear_motion()
	posture.cancel()
	conditions = Conditions.new()
	leader_pose.reset()
	leader_action.reset()
	background.remove(local_actor)
	last_outfit = ""
	update_suit()
	place_leader(event.stop,event.direction,data)

func update_effects(events:Array,now:int) -> Array:
	for event in events:
		effects.receive(spells.data.skills,effect_tables.icons,event,now)
	return effects.visible(now)

# Display messages can arrive before a full inventory update. They must
# never create a tradable item or remove one from the bag.
var appearance_changes := {}

func displayed_gear(slot:int) -> Dictionary:
	if appearance_changes.has(slot):
		return appearance_changes[slot]
	return inventory.first(slot)

# Attack poses of a weapon just equipped, still to be loaded (#246).
var strike_poses := []

# Runs after every visible actor has asked for its own pose, so a strike only
# takes the loader while it is idle.
func load_strikes():
	while strike_poses and not wardrobe.pending:
		if not wardrobe.select(suit,not female,pad.octant,strike_poses[0]) and wardrobe.pending:
			return
		strike_poses.pop_front()

func update_suit():
	if not visuals.has("parts"):
		return
	var ids := []
	for slot in [1,3,0,15,10]:
		ids.append(displayed_gear(slot).get(2,-1))
	var next_suit := Presentation.wardrobe(visuals.parts,items,not female,ids,riding)
	if suit and suit!=next_suit:
		if suit.Weapon!=next_suit.Weapon:
			strike_poses = ["NormalAttack","CritAttack","Magic"]
		leader_action.gear_changed()
		stage.reload_glow(0,leader_action.reload_wait.frame)
	suit = next_suit

func action_parts(travel_action,skin:Dictionary,male:bool,direction:int,track:RoleAction,dt:float) -> Array:
	travel_action.waiting = false
	if not skin or (skin.Rider and not travel_action.blink) or not travel_action.action():
		return []
	var key:String = wardrobe.select(skin,male,direction,travel_action.action(),travel_action!=posture)
	travel_action.waiting = not key and not wardrobe.pending.is_empty()
	travel_action.sampled_pose = wardrobe.poses.get(key,"")
	if travel_action==posture:
		outfit_pose = travel_action.sampled_pose
	var frames:Array = wardrobe.cache.get(key,[])
	if not frames:
		return []
	if travel_action.action()=="RunAttack":
		var slot := track.cycle.sample(dt,key,direction,frames.size(),travel_action.duration,true)
		if not track.cycle.audible:
			travel_action.sampled_pose = ""
			if travel_action==posture:
				outfit_pose = ""
		return frames[slot]
	var parts:Array = travel_action.sample(frames,key)
	if parts:
		track.cycle.interrupt(frames.size() if travel_action.finished else travel_action.sampled_slot)
	return parts

func bundled_suit() -> bool:
	if riding or suit.Rider or suit.Mantle or suit.Armor!="armor00" or suit.Head!="helm00":
		return false
	return (suit.Weapon=="kongshou" and not armed) or (suit.Weapon=="danshoujian01" and not Presentation.glowing(glow))

func entry_ready(gate,now:int,monsters:Dictionary,pending:Array=[]) -> bool:
	if not gate.visible_frames(now,stage,monsters,pending):
		return false
	# Unity opens the map only once the worn armor has a sprite. The bundled
	# body stands in for a failed load, never for one in progress (#282).
	if outfit_missing and display[5]==0:
		gate.blocker = "leader_sprite"
		return false
	if display[5]==0 and suit and not bundled_suit() and trip.active():
		if not gate.planned:
			gate.directions = Motion.entry_headings(trip.first_steps(terrain,map_id,hero),hero)
			gate.planned = true
		if not gate.prepare(wardrobe,suit,not female,motion.tired):
			return false
	gate.cancel()
	return true

func suit_frame(moving:bool,fraction:float,dt:=0.0) -> Array:
	outfit_pose = ""
	outfit_missing = false
	outfit_cycle = floori(fraction)
	if not online or not suit:
		return []
	if display[5]==1:
		posture.reset_view()
	if leader_pose.last and ((alive and conditions.stunned()) or display[5]==1):
		return leader_pose.last.outfit
	if posture.blink or (not riding and (is_seated() or is_flying())):
		var special := action_parts(posture,suit,not female,pad.octant,leader_action,dt)
		if special:
			outfit_cycle = leader_action.cycle.playback if posture.action()=="RunAttack" else posture.playback
			return special
		outfit_pose = ""
		if posture.waiting and leader_pose.last.get("outfit"):
			return leader_pose.last.outfit
	if leader_action.pose and display[5]==0:
		var special_key:String = wardrobe.select(suit,not female,leader_action.facing,leader_action.pose)
		if special_key:
			outfit_pose = wardrobe.poses.get(special_key,"")
			var selected := leader_action.sample(wardrobe.cache[special_key],special_key)
			outfit_cycle = leader_action.playback
			return selected
		if wardrobe.pending and leader_pose.last.get("outfit"):
			leader_action.hold()
			return leader_pose.last.outfit
	if bundled_suit():
		last_outfit = ""
		return []
	var stance := "Walk" if motion.walking else "Run"
	if striking:
		stance = "NormalAttack"
	elif not moving:
		stance = "NormalStand"
	var key:String = wardrobe.select(suit,not female,pad.octant,stance)
	if key:
		last_outfit = key
	elif moving and not striking and not motion.departure and not wardrobe.pending:
		# A missing optional animation must not move an idle pose.
		last_outfit = ""
	outfit_pose = wardrobe.poses.get(key,"")
	var frames:Array = wardrobe.cache.get(last_outfit,[])
	if not frames:
		# The bundled body carries a sword. Hold the worn outfit while the new
		# pose loads, or a bot with flying knives swings that sword (#246).
		var held:Array = leader_pose.last.get("outfit",[]) if wardrobe.pending and not riding else []
		outfit_missing = held.is_empty() and not wardrobe.unavailable(suit,not female,pad.octant,stance)
		return held
	var loop = leader_action.cycle
	if not key:
		if moving and not striking and wardrobe.pending:
			var previous:int = loop.pending_stride(dt,last_outfit,frames.size())
			if previous>=0:
				outfit_cycle = loop.playback
				if loop.audible:
					outfit_pose = wardrobe.poses.get(last_outfit,"")
				return frames[previous]
		return frames[mini(loop.shown,frames.size()-1)]
	if striking:
		var slot := floori(fraction*frames.size())%frames.size()
		loop.interrupt(slot)
		return frames[slot]
	var span := Motion.cycle_ms(speed)/1000.0 if moving else 1.0
	var slot:int = loop.sample(dt,key,pad.octant,frames.size(),span,moving)
	outfit_cycle = loop.playback
	if not loop.audible:
		outfit_pose = ""
	return frames[slot]

func sample_base(dt:float):
	if not online or state.outfit or display[5]==1 or (alive and conditions.stunned()):
		return
	var count:int = clips[action].count
	var loop = leader_action.cycle
	if striking:
		loop.interrupt(floori(state.fraction*count)%count)
		return
	var moving := action.ends_with("Run") or action.ends_with("Walk")
	var span := Motion.cycle_ms(speed)/1000.0 if moving else 1.0
	state.body_frame = loop.sample(dt,action,pad.octant,count,span,moving)
	state.voice_cycle = loop.playback
	if not loop.audible:
		state.cue = ""

func apply_outfit_voice():
	if not visuals.has("cues"):
		return
	if outfit_pose:
		state.voice_pose = outfit_pose
		state.voice_cycle = outfit_cycle
		state.cue = Presentation.voice(visuals.cues,female,outfit_pose)
	elif online and suit and not bundled_suit():
		# Wait for the local equipment clip instead of playing both voices.
		state.voice_pose = ""
		state.cue = ""

func refresh_shortcuts():
	update_suit()
	var weapon:Dictionary = displayed_gear(3)
	armed = not weapon.is_empty()
	if spells:
		var category := held_category()
		arrange_bar()
		sent_bar = bar.duplicate()
		glow = Presentation.style(visuals.glow,category,weapon[13],weapon[4]) if armed and visuals.has("glow") else {}

# Loại vũ khí đang cầm, -1 khi tay không.
func held_category() -> int:
	return items.get(str(displayed_gear(3).get(2,-1)),{}).get("Category",-1)

func arrange_bar():
	bar = Quick.arrange(spells.data.skills,shortcuts,held_category())

func quick_slots(learned,now:int) -> Array:
	var result := []
	for i in mini(bar.size(),Quick.SKILLS):
		var skill:Dictionary = spells.skill(bar[i])
		if skill.is_empty():
			result.append({})
			continue
		var timer := Quick.cooldown(learned,bar[i],now)
		result.append({"id":bar[i],"icon":effect_tables.icons.get(skill.Icon,[]),"timer":timer})
	return result

func refresh_bag(goods,events:Array) -> Dictionary:
	inventory.load_role(goods)
	var stop := {}
	for event in events:
		if event.get("reload",false):
			appearance_changes.clear()
		if event.has("body_slot"):
			if event.has("appearance") and event.body_slot in [1,3,0,15,10]:
				appearance_changes[event.body_slot] = event.appearance
			else:
				appearance_changes.erase(event.body_slot)
			if online and motion.path and not motion.departure and not motion.packet.has("path"):
				stop = {"stop":Vector2i(hero),"direction":motion.facing}
			motion.cancel()
			casting.chasing = -1
	refresh_shortcuts()
	var messages := []
	for event in events:
		if not event.get("notice","").is_empty():
			messages.append(event.notice)
	return {"messages":messages,"stop":stop}

func describe_item(row:Dictionary,amount:int) -> Dictionary:
	var item:Dictionary = items[str(row[2])]
	var key:String = item.IconBundleDir+"/"+item.Icon
	var score:Dictionary = rating.calculate(item,row[4],row[14] if row.get(14)!=null else {}) if item.IsEquip else {}
	return {"source":row,"db":row.get(1,-1),"id":row[2],"name":rating.label(item,row[4]),"count":amount,"icon":icons.get(key,[]),
		"units":score.get("StarLevel",0),"color":rating.score_color(score) if item.IsEquip else Color.WHITE}

func bag() -> Dictionary:
	var slots := {}
	var used := 0
	for row in inventory.entries:
		if row[3]<0:
			used += 1
	for index in inventory.slots:
		var row:Dictionary = inventory.slots[index]
		var item:Dictionary = items.get(str(row[2]),{})
		if not item.is_empty() and index>=0 and index<capacity:
			slots[index] = describe_item(row,row[9])
	return {"slots":slots,"capacity":capacity,"used":used}

# Túi không còn ô trống. Món đang mặc không chiếm ô.
func full() -> bool:
	return capacity>0 and inventory.entries.reduce(func(sum,row): return sum+int(row[3]<0),0)>=capacity

func is_seated() -> bool:
	return posture.seated

func is_flying() -> bool:
	return posture.flying

# keep_stick: ngón đang giữ cần thì không bị nhả, và đoạn đường do cần kéo vẫn chạy tiếp (KiemTheMobile#530).
func interrupt_activity(keep_stick:=false):
	combat.reset()
	skill_buttons.mode = 0
	skill_buttons.next_attack = 0
	loot.pickup.clear_attempted()
	camp.reset(0)
	auto_target.reset()
	posture.cancel()
	vendor = 0
	merchant.stop()
	trip.stop()
	if not keep_stick or lock_move or pad.intent.is_zero_approx():
		motion.cancel()
		motion.packet = {}
	casting.cancel_input()
	if not keep_stick:
		pad.clear_motion()
	clear_hunt()
	objective = {}
	seeking = 0
	reached = 0

func pause():
	pad.clear_motion()

func accept(event:InputEvent):
	if frozen or spectating:
		return
	match pad.accept(event,get_viewport_rect().size,pad_margin):
		"pulse":
			if online:
				queue_cast(0)
			elif not striking:
				striking = true
				age = 0
		"density":
			if not online and not striking:
				armed = not armed
				print("EQUIPMENT armed=",armed)

func clear_hunt():
	casting.stop_quest()
	gathering.stop_quest()
	hunt.clear()

func skill_finished(now:int=Time.get_ticks_msec()) -> bool:
	return not casting.waiting and skill_timing.ready(now)

func ready_to_move(now:int) -> bool:
	return alive and not loot.selling and conditions.steer_allowed() and skill_finished(now) and now>=skill_timing.action_end

func queue_cast(index:int,directional:=false) -> String:
	if spectating or not online or frozen or index<0 or index>=bar.size() or bar[index]<=0:
		return ""
	if not alive:
		return casting.DEAD
	if loot.selling:
		return casting.STALL
	if is_flying() or not ready_to_move(Time.get_ticks_msec()):
		return ""
	if casting.chasing==bar[index] and motion.following>=0 and motion.following==casting.selected and motion.path:
		return ""
	if merchant.active:
		interrupt_activity()
	trip.stop()
	reached = 0
	clear_hunt()
	seeking = 0
	auto_target.queued = -1
	camp.stop()
	combat.return_at = 0
	casting.pending = bar[index]
	casting.directional = directional
	return ""

func ride(on:bool,now:int):
	riding = on
	ride_ready = now+RIDE_WAIT
	update_suit()

func attack_choice(session:Dictionary,now:int,quest:bool) -> Dictionary:
	if not spells or not combat.mode or combat.return_at or now<combat.pause_until:
		return {"wait":true}
	if not combat.slots or combat.ring!=bar:
		var equipped:Dictionary = inventory.first(3)
		var weapon:Dictionary = {} if not equipped else items.get(str(equipped[2]),{"unknown":true})
		combat.configure(train_skills,duel_skills,session,spells,weapon,bar)
	var pk:bool = combat.mode==skill_buttons.PK or (not quest and auto_target.attacker!=-1)
	var id:int = combat.select(pk,bar[0] if bar else -1,session,spells,aid.buffs(session,effects.active))
	if id<=0:
		return {"wait":true}
	var previous:int = hunt.assigned if quest else auto_target.last
	var row:Dictionary = session.monsters.get(previous,{})
	var live:bool = row.get(9,0)>0 and (not quest or row.get(11)==objective.id)
	var skill:Dictionary = spells.skill(id)
	var mounted:bool = skill.get("HorseLimit",false) and session.get("riding",riding)
	if mounted and now<ride_ready:
		return {"wait":true}
	var action:Dictionary = combat.before_attack(now,mounted,live,hero,session.get("auto_config",{}))
	if action.has("dismount"):
		ride_ready = now+RIDE_RETRY
	return action if action else {"id":id,"radius":skill.get("AttackRadius",-1)}

# Distance is measured to the sprite. The packet may already contain
# the destination of a monster whose movement is still in progress.
func targeting(session:Dictionary) -> Dictionary:
	var extra := {}
	if creatures:
		extra.creatures = creatures
	if display_queue.monsters.ids:
		extra.monster_slots = display_queue.monsters.ids
	if display_queue.peers[0].ids:
		extra.player_slots = display_queue.peers[0].ids
	return session.merged(extra,true) if extra else session

func tick_auto_button(session:Dictionary,now:int=Time.get_ticks_msec()) -> Dictionary:
	if not skill_buttons.mode or not online or not alive or frozen or objective or not pad.intent.is_zero_approx():
		return {}
	if casting.pending>=0 or casting.chasing>=0 or not ready_to_move(now) or is_flying() or not conditions.action_allowed():
		return {}
	if motion.path or striking or session.get("has_stall",false) or loot.selling:
		return {}
	if combat.mode and combat.region!=map_id:
		combat.reset()
		skill_buttons.mode = 0
		return {}
	if combat.mode!=skill_buttons.mode:
		combat.start(skill_buttons.mode,map_id,hero,now)
	if combat.return_at or now<combat.pause_until or not skill_buttons.due(now):
		return {}
	auto_target.advance(now)
	var choice:Dictionary = attack_choice(session,now,false)
	if not choice.has("id"):
		return choice
	var allowed:bool = tables.get("rules",{}).get(str(map_id),{}).get("AllowPK",false)
	casting.selected = auto_target.choose(now,targeting(session),players,hero,allowed,visuals.get("factions",{}),
		skill_buttons.mode==skill_buttons.PK,choice.radius)
	if casting.selected<0:
		return {}
	auto_target.queued = casting.selected
	casting.directional = false
	casting.pending = choice.id
	return {}

func auto_support(session:Dictionary,now:int) -> Dictionary:
	if not online or not alive or loot.selling:
		skill_buttons.mode = 0
		return {}
	if frozen or not conditions.action_allowed() or not session.get("auto_config") or not spells:
		return {}
	var farming:bool = fighting_task()
	if not farming and not skill_buttons.mode:
		return {}
	if now<aid.positive_at and (session.faction!=5 or now<aid.healer_at):
		return {}
	# Đang kéo cần thì chưa tự buff, vì ra chiêu làm nhân vật đứng lại; thả cần là buff. Nga My còn phải cứu đồng đội nên vẫn chạy (KiemTheMobile#530).
	if session.faction!=5 and not pad.intent.is_zero_approx():
		return {}
	var gear:Dictionary = inventory.first(3)
	var weapon:Dictionary = {} if not gear else items.get(str(gear[2]),{"unknown":true})
	var ready:bool = ready_to_move(now) and not is_flying() and (casting.pending<0 or casting.quest!=0)
	var enemy := false
	if ready and skill_buttons.mode==skill_buttons.PK and session.faction==5 and not farming and players:
		var allowed:bool = tables.rules.get(str(map_id),{}).get("AllowPK",false)
		var rival:Dictionary = relations.candidate(session,players,hero,allowed,false,false)
		enemy = not rival.is_empty() and hero.distance_to(rival.point)<=800
	var choice:Dictionary = aid.select(now,session,spells,players,hero,effects.active,weapon,ready,enemy)
	if not choice:
		return {}
	var action:Dictionary = casting.prepare(choice.id,spells,weapon,session,hero,motion.facing,false,choice.target)
	if action.has("skill"):
		if action.target>0:
			sprite_index.marked = action.target
		# Keep the user's selection. Do not resume an old chase after a heal.
		casting.stop_quest()
		casting.chasing = -1
		motion.cancel()
	return action

func receive_casts(session:Dictionary) -> Dictionary:
	if session.get("scene_marks"):
		scene_marks.receive(session.scene_marks)
	for attacker in session.get("attackers",[]):
		var enabled:bool = skill_buttons.mode!=0 and session.get("auto_config",{}).get(1,{}).get(8,false)
		auto_target.force(Time.get_ticks_msec(),attacker,players,enabled,objective.get("type")=="monster")
	if session.get("duel_result",{}):
		magic.duel(session.duel_result,session.local_id,players,session.rate)
	local_actor = session.get("local_id",-1)
	for row in session.get("skill_events",[]):
		var actor:int = row[1]
		var sex := -1
		if actor==local_actor and alive:
			sex = int(female)
		elif players.has(actor) and players[actor].hp>0:
			sex = int(not players[actor].male)
		elif not creatures.has(actor):
			continue
		if session.get("trace_visual",false):
			print("VISUAL cast=",row[3]," low=",int(session.rate<=20)," sex=",sex)
		var skill:Dictionary = spells.data.skills.get(str(row[3]),{})
		if skill and sex!=-1:
			if actor==local_actor:
				leader_action.cast(skill,row.get(6,false),row.get(2,pad.octant),session.get("attack_speed",0),session.get("cast_speed",0),is_flying(),conditions.stunned() or not display_queue.due(actor))
			else:
				RoleAction.remote(players[actor],session,row,skill,display_queue.due(actor))
		magic.cast(actor,skill,sex,session.rate,display[8]==1)
	if session.get("trace_visual",false) and session.get("auras"):
		print("VISUAL aura low=",int(session.rate<=20))
	if spells:
		for event in session.get("steering",[]):
			if event.has("buffs") and players.has(event.peer):
				magic.recover_buffs(event.peer,event.buffs,spells.data.skills,session.now,session.rate)
	var prepared := false
	for row in session.get("auras",[]):
		if row.has("resident"):
			# Remove stale state before attaching an effect to a new spawn.
			if not prepared:
				sync_residents(session)
				prepared = true
			if not is_same(sprite_index.residents.get(row[1]),row.resident):
				continue
		magic.aura(row,session.now,session.rate)
	if tables.get("offices"):
		for mark in offices.sync(session,players,tables.offices):
			magic.aura(mark,0,session.rate)
	if session.get("trace_visual",false) and session.get("bursts"):
		print("VISUAL burst=",session.bursts.size()," low=",int(session.rate<=20)," hidden=",display[9])
	if session.get("flights"):
		if session.get("trace_visual",false):
			print("VISUAL flight=",session.flights.filter(func(row): return not row.has("ground") and not row.has("remove")).size()," low=",int(session.rate<=20)," hidden=",display[10])
		var points := magic_points()
		for row in session.flights:
			magic.spawn(row,points,session.rate,display[10]==1)
	for row in session.get("bursts",[]):
		magic.burst(row,magic_points(),session.rate,display[9]==1)
	var warning := ""
	if own_hits.advance(Time.get_ticks_msec(),session.hits,session.get("vitals",{})) and display[11]==0:
		heal_ring.play(Time.get_ticks_msec(),self,stage,own_hits.calm)
	for hit in session.hits:
		if own_hits.owns(hit):
			continue
		if hit.leader:
			hits.queue(hit,hero)
		elif hit.monster:
			var source:Dictionary = creatures.get(hit.target,fallen.get(hit.target,{}))
			hits.queue(hit,source.get("point",hit.point))
		elif players.has(hit.target):
			hits.queue(hit,players[hit.target].point)
	skill_timing.update(session,visuals.get("factions",{}))
	for event in session.casts:
		if event.has("result"):
			# Kết quả này trả lời chiêu của bot. Mục tiêu tiếp theo là do bot chọn (KiemTheMobile#373).
			if spectating:
				continue
			warning = casting.resolve(event.result)
			if event.result in [2,7,9]:
				var now := Time.get_ticks_msec()
				if fighting_task():
					casting.stop_quest()
					casting.selected = hunt.replace_target(now,targeting(session),objective.id,hero)
				else:
					var allowed:bool = tables.get("rules",{}).get(str(map_id),{}).get("AllowPK",false)
					casting.selected = auto_target.replace_target(now,targeting(session),players,hero,allowed,visuals.get("factions",{}),
						skill_buttons.mode==skill_buttons.PK)
		else:
			var confirmed:Dictionary = spells.skill(event.id) if spells and event.has("id") else {}
			if confirmed and alive:
				# A known local cast also releases the wait. The timing guard
				# still controls the next action if the result arrives later.
				skill_timing.confirm(confirmed,Time.get_ticks_msec())
				casting.waiting = false
			if is_flying() or not alive:
				continue
			seeking = 0
			motion.cancel()
			posture.cancel()
			if hero.distance_to(event.point)>=100:
				hero = event.point
			if not confirmed:
				continue
			motion.facing = event.facing
			pad.octant = posmod(motion.facing,8)
			if display_queue.due(local_actor) and not conditions.stunned():
				striking = true
				age = 0
	if not warning.is_empty():
		return {"warning":warning}
	return {}

func prepare_support(session:Dictionary,now:int) -> Dictionary:
	if casting.quest and (not online or not alive or not pad.intent.is_zero_approx() or not casting.valid_quest(reached,objective,tasks,session)):
		if casting.chasing>=0:
			motion.cancel()
		casting.stop_quest()
		return {"defer":true}
	if casting.pending<0 and (combat.return_at or now<combat.pause_until or camp.busy() or merchant.active or loot.approach>=0 or now<loot.blocked_until):
		return {"defer":true}
	return auto_support(session,now)

func cast_step(session:Dictionary) -> Dictionary:
	var reply := receive_casts(session)
	if reply:
		return reply
	var support := prepare_support(session,Time.get_ticks_msec())
	if support:
		return {} if support.has("defer") else support
	return attack_step(session)

# Giữ nút thì chiêu được thử lại mười lần mỗi giây, lúc nhả còn một lần cuối. Cả lượt giữ chỉ báo không có mục tiêu một lần (KiemTheMobile#528).
func already_told(id:int) -> bool:
	if unmet.has(id):
		if not still_held(unmet[id]):
			unmet.erase(id)
		return true
	for held in skill_buttons.fingers.values():
		if held.skill==id:
			unmet[id] = held
	return false

func still_held(hold:Dictionary) -> bool:
	return skill_buttons.fingers.values().any(func(held): return is_same(held,hold))

func attack_step(session:Dictionary,now:=Time.get_ticks_msec()) -> Dictionary:
	for id in unmet.keys():
		if casting.pending!=id and not still_held(unmet[id]):
			unmet.erase(id)
	# Status packets can arrive after a tap but before this frame's send.
	if casting.pending>=0 and not conditions.steer_allowed():
		casting.stop_quest()
		casting.pending = -1
		casting.directional = false
		auto_target.queued = -1
		return {}
	if is_flying() or not skill_finished() or not conditions.action_allowed():
		return {}
	var automatic_step := tick_auto_button(session)
	if automatic_step:
		return automatic_step
	var again:bool = casting.pending<0 and casting.chasing>=0
	if again:
		if not conditions.move_allowed() or session.get("has_stall",false) or not pad.intent.is_zero_approx() or (not session.monsters.has(casting.selected) and not players.has(casting.selected)):
			casting.chasing = -1
			motion.cancel()
			return {}
		if motion.following==casting.selected and motion.following>=0:
			if motion.departure or now<motion.next_follow:
				return {}
			var point:Vector2
			if players.has(casting.selected):
				point = players[casting.selected].point
			else:
				var unit:Dictionary = session.monsters[casting.selected]
				point = casting.mob_position(casting.selected,unit,creatures)
			if hero.distance_to(point)>motion.follow_range:
				return follow_step(point,motion.follow_range,auto_target.queued>=0,now)
		elif not motion.path.is_empty():
			return {}
		casting.pending = casting.chasing
	if casting.pending<0:
		return {}
	seeking = 0
	motion.cancel()
	var id:int = casting.pending
	var by_direction:bool = casting.directional and not again and not casting.quest
	casting.directional = false
	casting.pending = -1
	casting.chasing = -1
	var equipped:Dictionary = inventory.first(3)
	var weapon:Dictionary = {} if equipped.is_empty() else items.get(str(equipped[2]),{"unknown":true})
	var peer := {}
	var skill:Dictionary = spells.skill(id)
	var quest_target:bool = reached and objective.get("type")=="monster" and session.monsters.has(casting.selected)
	var automatic:bool = skill_buttons.mode!=0 and not quest_target and auto_target.queued>=0
	if automatic:
		var mob:Dictionary = session.monsters.get(auto_target.queued,{})
		var valid:bool = casting.eligible(mob,session.camp) if mob else players.has(auto_target.queued)
		if not valid or casting.selected!=auto_target.queued:
			auto_target.queued = -1
			return {}
	if not by_direction and skill and preload("quickbar.gd").needs_target(skill):
		var allow:bool = tables.get("rules",{}).get(str(map_id),{}).get("AllowPK",false)
		if automatic and not session.monsters.has(casting.selected) and not auto_target.challenge(session,players,casting.selected,allow):
			auto_target.queued = -1
			return {}
		peer = casting.choose_target(skill,session,hero,players,allow,quest_target or combat.training,not automatic and not quest_target,creatures)
	var attempt:Dictionary = casting.prepare(id,spells,weapon,session,hero,motion.facing,again,-1,peer,by_direction)
	var by_auto:bool = not again and (automatic or casting.quest!=0)
	if by_auto:
		combat.used()
	if not attempt.has("approach"):
		auto_target.queued = -1
		casting.stop_quest()
	elif automatic:
		auto_target.queued = casting.selected
	if peer and not attempt.has("warning"):
		sprite_index.marked = peer.id
		relations.target = peer.id if players.has(peer.id) else 0
	if attempt.has("approach"):
		if not conditions.move_allowed():
			casting.chasing = -1
			casting.stop_quest()
			auto_target.queued = -1
			return {}
		return follow_step(attempt.approach,attempt.stop,automatic,now)
	# Unity's auto fight casts with silentMode (KTAutoFightManager_Logic.cs:476); only the player's own tap explains a refusal.
	if by_auto and attempt.has("warning"):
		return {}
	if attempt.get("warning")==casting.NOBODY and already_told(id):
		return {}
	return attempt

func follow_step(target:Vector2,distance:int,automatic:bool,now:int) -> Dictionary:
	# A short step from inside a wall may end in the wall too. Head for the target instead.
	var point := Motion.follow_point(hero,target,speed,action.ends_with("Walk")) if terrain.walkable(hero) else target
	var route:Dictionary = terrain.journey(hero,point,hero)
	if not route.path:
		casting.chasing = -1
		casting.stop_quest()
		if automatic:
			auto_target.path_failed(casting.selected,automatic)
			auto_target.queued = -1
		if hunt.assigned>=0 and hunt.assigned==casting.selected:
			hunt.path_failed(casting.selected)
			return {}
		return {"warning":"Vị trí đích không thể đến được!"}
	var packet := start_route(route)
	motion.packet = {}
	motion.following = casting.selected
	motion.follow_range = distance
	motion.next_follow = now+Motion.FOLLOW_MS
	return packet

func joystick_notice() -> String:
	var reason := ""
	if alive and not is_flying() and not pad.intent.is_zero_approx():
		if loot.selling:
			reason = "Trong trạng thái bán hàng không thể di chuyển!"
		elif not conditions.steer_allowed():
			reason = "Đang trong trạng thái bị khống chế, không thể di chuyển!"
	if previous_refusal==reason:
		return ""
	previous_refusal = reason
	return reason

func needs_pose() -> bool:
	return online and display[5]==0 and not suit.is_empty() and not bundled_suit()

func start_route(route:Dictionary) -> Dictionary:
	if spectating:
		return {}
	var packet:Dictionary = motion.start(route)
	if motion.initial and needs_pose():
		motion.defer_departure(hero,speed)
		if motion.departure:
			return packet.merged({"held_for_pose":true})
	return packet

func advance_leader(now:int,dt:float):
	# Confusion disables input while a server-directed walk can still advance.
	var allow:bool = not loot.selling and ready_to_move(now) and conditions.steer_allowed()
	if allow and not pad.intent.is_zero_approx():
		motion.marker = Vector2.INF
		casting.chasing = -1
		if trip.active() or trip.transferring():
			trip.stop()
		if reached:
			reached = 0
			clear_hunt()
		if camp.busy():
			camp.stop()
		if merchant.active:
			merchant.stop()
	var origin:Vector2 = motion.drive(terrain,hero,pad.intent*Vector2(1,-1) if alive else Vector2.ZERO,
		speed,now,lock_move,allow)
	if motion.packet.has("path") and motion.initial and needs_pose():
		motion.defer_departure(origin,speed)
	if motion.departure:
		if needs_pose():
			var stance := "Walk" if motion.walking else "Run"
			var key:String = wardrobe.select(suit,not female,motion.facing,stance)
			# An unavailable optional outfit uses the bundled locomotion.
			if not key and wardrobe.pending:
				return
		origin = Vector2(motion.departure.origin)
		motion.release_departure()
	hero = motion.integrate(origin,speed,dt)

func step(dt:float,real_dt:float=-1.0):
	elapsed += dt
	var airborne := is_flying()
	if not alive:
		posture.cancel()
	elif online and (airborne or posture.seated or posture.pending):
		if not airborne and (motion.path or not pad.intent.is_zero_approx()):
			posture.cancel()
		else:
			hero = posture.advance(hero,motion,dt if real_dt<0 else real_dt,conditions.stunned() or display[5]==1)
	if not conditions.stunned():
		if display_queue.due(local_actor) and alive and leader_action.waiting and leader_action.waiting.name!="Wound" and not airborne:
			striking = true
			age = 0
		else:
			age += dt*1000
	var next := ("Female-" if female else "")+("MeleeW" if armed else "Free")
	if striking and action.trim_prefix("Female-") in ["FreeAttack","MeleeWCut"] and age>=clips[action].count*clips[action].period:
		striking = false
	if motion.departure and (not alive or striking or airborne or frozen or not conditions.steer_allowed()):
		motion.cancel()
	if seeking and (striking or not alive or not pad.intent.is_zero_approx()):
		seeking = 0
		motion.cancel()
	if striking:
		next += "Cut" if armed else "Attack"
	elif online:
		var old := hero
		if not airborne and alive and not frozen and conditions.move_allowed():
			advance_leader(Time.get_ticks_msec(),dt)
		pad.octant = posmod(motion.facing,8)
		next += ("Walk" if motion.walking else "Run") if hero!=old or motion.departure or posture.blink or (alive and not frozen and dt>0 and speed>0 and motion.interpolating()) else "NormalStand"
	elif pad.intent.length()>0:
		var move:Vector2 = pad.intent*Vector2(1,-1)*dt*325
		var n := maxi(1,ceili(move.length()/5))
		move /= n
		var old := hero
		for i in n:
			if terrain.walkable(hero+Vector2(move.x,0)):
				hero.x += move.x
			if terrain.walkable(hero+Vector2(0,move.y)):
				hero.y += move.y
		# Without a map there is nothing to walk on, yet the stick still turns the model.
		next += "Run" if hero!=old or not map_id else "NormalStand"
	else:
		next += "NormalStand"
	if online:
		leader_action.advance(dt if real_dt<0 else real_dt,alive,next.ends_with("Walk") or next.ends_with("Run"),
			riding,airborne or is_seated(),pad.octant,conditions.active.get(Conditions.HURT,0.0),display[5]==1,conditions.stunned(),display_queue.due(local_actor))
	if next!=action:
		action = next
		cue = Presentation.voice(visuals.cues,female,action) if visuals.has("cues") else ""
		print("POSE ",action," heading=",pad.octant)
		age = 0

# The host installs packet updates first. Movement and animation remain
# continuous while state transitions wait for each group's own turn.
func begin_actor_frame(dt:float):
	display_queue.begin_roles(local_actor)
	if alive:
		conditions.refresh(dt,display_queue.due(local_actor))

func advance(dt:float,trial:Dictionary,margin:float) -> Array:
	if display_queue.current==null:
		begin_actor_frame(dt)
	var turns:Dictionary = display_queue.render_turns(local_actor)
	display_queue.advance()
	pad_margin = margin
	step(minf(dt,0.1),dt)
	# The 100 ms movement cap must not slow renderer waits.
	glow_elapsed += dt
	background.apply_opacity(local_actor,conditions.opacity,Time.get_ticks_msec(),hero,terrain.zones(),terrain.side(),motion.interpolating() or is_flying())
	var view := get_viewport_rect().size
	var anchor := (view/2+Vector2(0,44)).round()
	var zoom := 300.0/clampf(display[2],150.0,450.0)
	var follow:Vector2 = camera.advance(hero,dt,online and not trial.actors and not frozen)
	var focus := anchor+((hero-follow)*Vector2(1,-1)*zoom).round()
	var place := region()
	var extent := Vector2(place.get("Width",0),place.get("Height",0))
	var still:Vector2 = camera.inside(focus,hero.round(),view,zoom,extent)
	# Rung lệch cả phép chiếu của khung này nên cảnh, người và nhãn vẫn khớp nhau. Khung nhìn dời theo để không gọi thêm ô map nào, chỗ chạm
	# xuống đất trừ lại ở check_ground(). Vị trí nhân vật và máy quay không đổi.
	focus = still
	var jolt := own_hits.jolt(Time.get_ticks_msec())
	if jolt:
		focus = camera.inside(still+(jolt*view.x).round(),hero.round(),view,zoom,extent)
	sway = focus-still
	var origin := focus-hero.round()*Vector2(1,-1)
	scale = Vector2.ONE*zoom
	position = focus*(1-zoom)
	var viewport := Rect2(still-still/zoom+sway,view/zoom)
	var area := viewport.grow(120)
	var duration:float = clips[action].period*clips[action].count
	if online and (action.ends_with("Run") or action.ends_with("Walk")):
		duration = Motion.cycle_ms(speed)
	loot.project(drops,items,icons,origin,area,focus,zoom,rating,Time.get_ticks_msec(),terrain.zones(),terrain.side(),display[1],drop_pivots,dt)
	var points := magic_points() if magic.running or magic.motion or magic.auras else {}
	var labels:Array = hits.advance(Time.get_ticks_msec(),origin,hero,players,creatures,fallen,turns)
	labels.append_array(own_hits.rows(Time.get_ticks_msec(),origin,hero))
	warnings.follow(Time.get_ticks_msec(),origin,area,online)
	heal_ring.follow(Time.get_ticks_msec(),origin+hero*Vector2(1,-1))
	flush.follow(own_hits.flush(Time.get_ticks_msec()) if display[11]==0 else 0.0,origin+hero*Vector2(1,-1),self)
	var visible_players := advance_players(minf(dt,0.1),origin,area,dt)
	if other_actions:
		tick_other_actions(turns)
	state = {"viewport":viewport,"anchor":anchor,"target":sprite_index.marked,"role_headers":online and not trial.actors,"auras":effect_frames(points,display[11]==1,dt,display[8]==1),"magic":magic.advance(dt,points,terrain.zones(),terrain.side()),"tint":conditions.tint(),"outfit":suit_frame(action.ends_with("Run") or action.ends_with("Walk"),age/duration,dt),"loot":loot.labels,"display":display,"zoom":zoom,"cue":cue,"glow":glow,"hits":labels,"players":visible_players,"origin":origin,"area":area,"focus":focus,"hero":hero,"margin":margin,
		"portrait":portrait,"title":title,"town":region().get("Name",""),"armed":armed,"striking":striking,"trial":trial,
		"age":age,"elapsed":elapsed,"glow_elapsed":glow_elapsed,"action":action,"stick":pad.presentation(view,margin),"intent":pad.intent,"facing":pad.octant,
		"fraction":age/duration}
	load_strikes()
	if online:
		if scene_marks.live or scene_marks.incoming:
			state.scene_marks = scene_marks.advance(dt)
		state.depth = conditions.opacity.depth
		state.local_actor = local_actor
	if online and not frozen:
		state.cell_changed = leader.observe(hero)
		state.map_point = leader.sample
	sample_base(dt)
	apply_outfit_voice()
	if motion.marker.is_finite() and not motion.path:
		motion.marker = Vector2.INF
	if online or motion.marker.is_finite():
		if not ground.playback.has("key"):
			ground.playback.key = magic.request(75,"Aura",0)
		var ring:Dictionary = ground.marker(motion.marker,magic.clips.get(ground.playback.key,{}),dt,terrain.zones(),terrain.side())
		if ring:
			state.auras.append(ring)
	if sprite_index.marked>0:
		state.selection = preload("selection.gd").locate(
			sprite_index.marked,origin,players,creatures,fallen,sprite_index.residents)
	state.mounted = riding
	state.lift = posture.lift
	state.trail = posture.trail
	leader_pose.leader(state,(alive and conditions.stunned()) or display[5]==1)
	var radar := Rect2(focus-Vector2(600,600),Vector2(1200,1200)) if online and region().get("ShowMiniMap",false) else viewport
	var ids:Array = terrain.plan(origin,area.merge(radar),hero,dt)
	state.margin_tiles = terrain.margin_tiles(viewport,radar)
	display_queue.end_frame()
	return ids

func render(tiles:Dictionary) -> Dictionary:
	terrain.render(tiles)
	stage.animate(elapsed,display)
	stage.render(state)
	var output := state.duplicate(true)
	output.role_status = background.samples
	output.voice_owner = background.samples.get(local_actor,{}).get("serial",0)
	return output

func snapshot() -> Dictionary:
	return {"facing":pad.octant,"action":action,"armed":armed,"owner":pad.owner_finger,
		"intent":pad.intent,"striking":striking,"hero":hero}

func village_options(ids:Array) -> Array:
	var choices := []
	for id in ids:
		var map:Dictionary = tables.maps.get(str(id),{})
		if not map.is_empty():
			choices.append({"id":id,"label":map.Name})
	return choices

# The definition of the current map, empty before the first one is loaded.
func region() -> Dictionary:
	return tables.maps.get(str(map_id),{})

func change_region(data:Dictionary):
	if data.is_empty():
		return
	pad.clear_motion()
	skill_timing.action_end = -1
	striking = false
	markers = MapPoints.indexed(data.markers)
	if not data.has("id"):
		return
	display_queue.reset()
	posture.cancel()
	map_id = data.id
	terrain.configure(data,region())

func show_creatures():
	for group in [creatures,fallen]:
		for unit in group.values():
			MonsterAction.show(unit)
	stage.set_monsters(creatures,fallen)

func actor_request(population:Dictionary) -> Dictionary:
	var now := Time.get_ticks_msec()
	if stage.live() and population.has("units"):
		stage.set_rows(population.units)
		resident_opacity.replace(population.units,now)
	stage.follow_hero(hero,now)
	show_creatures()
	stage.tick_gates(now,terrain.zones(),terrain.side())
	resident_opacity.sample(now,terrain.zones(),terrain.side())
	stage.set_looks(resident_opacity.looks())
	stage.collect(state.area,state.origin)
	if not display_queue.order.is_empty():
		for peer in state.players:
			peer.prefs = display_queue.settings(display_queue.PEER,peer.id,players[peer.id],display)
		for entry in stage.onscreen():
			if entry.portal:
				continue
			var id:int = entry.actor[0]
			var group:int = display_queue.MONSTER if entry.hostile else display_queue.NPC
			var actors:Dictionary = (fallen if fallen.has(id) else creatures) if entry.hostile else residents
			if actors.has(id):
				entry.prefs = display_queue.settings(group,id,actors[id],display)
	for entry in stage.onscreen():
		if entry.trail and entry.get("prefs",display)[7]!=0:
			# Quái đang ẩn thì bỏ hẳn bóng, hiện lại giữa chừng cũng không vẽ tiếp.
			creatures[entry.actor[0]].dash.stop_trail()
			entry.trail = null
	return stage.next_clip(display)

func actor_ready(request:Dictionary,clip:Dictionary):
	stage.complete(request,clip)

func take_movement() -> Dictionary:
	var packet:Dictionary = motion.packet
	motion.packet = {}
	return {} if spectating else packet

func stand_for_transfer():
	motion.cancel()
	if not is_flying():
		posture.cancel()
	striking = false

func portal(dt:float,level:int) -> Dictionary:
	var gate:Dictionary = gates.poll(dt,hero,level,stage.gates(),tables.maps)
	if gate.has("key"):
		gate.attempt = trip.request_id(map_id,gate.map)
		stand_for_transfer()
	return gate

const OtherActions = preload("other_actions.gd")
var other_actions := {}

func queue_other_action(id:int,process:Dictionary,finish:Dictionary={}):
	if not other_actions.has(id):
		other_actions[id] = OtherActions.new()
	other_actions[id].enqueue(process,finish)

func tick_other_actions(turns:Variant=null):
	for id in other_actions.keys():
		if not other_actions.has(id):
			continue
		if id==local_actor:
			if not alive:
				continue
		elif players.has(id) and players[id].hp<=0:
			continue
		elif not players.has(id) and not creatures.has(id) and not sprite_index.residents.has(id):
			other_actions.erase(id)
			continue
		if turns==null or turns.has(id):
			other_actions[id].tick()

var sprite_index = preload("sprite_index.gd").new()
var creatures := {}
var fallen := {}

func release_actor(group:Dictionary,id:int):
	if is_same(group,players):
		background.remove(id)
		stage.forget_glow(id)
		if group.get(id,{}).has("posture"):
			group[id].posture.stop_trail()
	if not group.has(id):
		return
	if is_same(group,players):
		display_queue.leave_peer(id)
		offices.ranks.erase(id)
	else:
		display_queue.monsters.remove(id)
		if group[id].has("dash"):
			group[id].dash.cancel()
	other_actions.erase(id)
	sprite_index.release(group,id,magic.auras,hits)
	if relations.target==id:
		relations.target = 0
	if casting.selected==id:
		if casting.chasing>=0:
			motion.cancel()
			casting.chasing = -1
		casting.stop_quest()
		casting.selected = -1

const MonsterAction = preload("monster_action.gd")

const BADGES := ["nv_nhan","nv_tra"]

func sync_residents(session_data:Dictionary):
	residents = session_data.get("residents",{})
	if not session_data.has("residents"):
		return
	var changes:Array = sprite_index.sync(residents,session_data.get("npc_states"),
		session_data.get("population",{}).has("units"),session_data.get("npc_revision",0),
		magic.allows_aura(session_data.get("rate",0.0)))
	display_queue.sync_npcs(residents,sprite_index.retired)
	if sprite_index.retired:
		sprite_index.retire_effects(magic.auras,hits,other_actions)
		for id in sprite_index.retired:
			stage.retire_npc(id-sprite_index.NPC_BASE,sprite_index.retired[id])
			resident_opacity.active.erase(id-sprite_index.NPC_BASE)
	# Gói đã có huy hiệu thì ui vẽ trên nhãn NPC (quest_marks.gd), ở đây không phát hiệu ứng cũ nữa.
	if not visuals.get("kit",{}).get("nhan-ten",{}).has_all(BADGES):
		for mark in changes:
			magic.aura(mark,0,session_data.rate)

func creature_step(session_data:Dictionary,dt:float):
	bot_headers = session_data.get("bot_headers",{})
	sprite_index.refresh_fields(session_data.get("population",{}))
	sync_residents(session_data)
	var now := Time.get_ticks_msec()
	if session_data.get("phase")=="playing":
		var allowed:bool = tables.get("rules",{}).get(str(map_id),{}).get("AllowPK",false)
		background.update(session_data,allowed,now,players)
	var units:Dictionary = session_data.monsters
	var inserted:int = session_data.get("population",{}).get("inserted",0)
	if inserted:
		release_actor(creatures,inserted)
		release_actor(fallen,inserted)
		if units.has(inserted):
			stage.respawn(inserted,units[inserted].get(11,0))
	for id in creatures.keys():
		if not units.has(id):
			release_actor(creatures,id)
		elif units[id][9]<=0:
			var actor:Dictionary = creatures[id]
			if actor.has("dash"):
				actor.dash.cancel()
			for event in session_data.steering:
				if event.get("monster")==id and event.has("spawn"):
					actor.point = event.spawn
					actor.motion.facing = event.direction
			fallen[id] = {"row":[id,units[id][11],"",0,0,actor.motion.facing,true],
				"point":actor.point,"motion":actor.motion,"opacity":actor.conditions.opacity,"tint":actor.get("tint",Color.WHITE),"action":"die","age":0.0,"phase":0.0}
			display_queue.fall(id,actor,fallen[id])
			other_actions.erase(id)
			creatures.erase(id)
	for id in fallen.keys():
		var actor:Dictionary = fallen[id]
		actor.age += dt
		# The HP <= 0 branch returns before the three-second cleanup timer.
		if not units.has(id) or units[id][9]>0:
			release_actor(fallen,id)
		else:
			actor.opacity.sample(now,actor.point,terrain.zones(),terrain.side())
			actor.tint = actor.opacity.tint(actor.tint)
			actor.phase = minf(1.0,actor.age/0.5)
	for id in units:
		var row:Dictionary = units[id]
		if row[9]<=0:
			continue
		if not creatures.has(id):
			var walk = Motion.new()
			walk.facing = row[8]
			if spells and row.get(14):
				magic.recover_buffs(id,row[14],spells.data.skills,session_data.get("now",0),session_data.get("rate",0))
			magic.monster_rank(id,row.get(17,0),session_data.get("rate",0))
			creatures[id] = {"conditions":Conditions.new(),"point":Vector2(row[6],row[7]),"motion":walk,"running":false}
			display_queue.monsters.add(id)
			MonsterAction.stand(creatures[id],true)
	if display_queue.current!=null:
		display_queue.render_turns(local_actor)
	for event in session_data.steering:
		if not event.has("monster") or not creatures.has(event.monster):
			continue
		var unit:Dictionary = creatures[event.monster]
		if event.has("blink"):
			creature_blink(unit,event)
		elif event.has("concealed"):
			unit.conditions.opacity.concealed = event.concealed
		elif event.has("condition"):
			var forced:Dictionary = unit.conditions.change(event.condition,unit.point,unit.motion)
			if forced:
				creature_blink(unit,forced)
			elif event.condition[4]==1 and event.condition[2] in [Conditions.PULL,Conditions.SHOVE] and event.condition[3]>0:
				MonsterAction.wound(unit,event.condition[3],display_queue.due(event.monster))
		elif event.has("spell"):
			unit.motion.cancel()
			if unit.point.distance_to(event.point)>=100:
				unit.point = event.point
			var skill:Dictionary = spells.skill(event.spell) if spells else {}
			if skill:
				MonsterAction.cast(unit,event,skill,display_queue.due(event.monster))
		elif event.has("spawn"):
			MonsterAction.stand(unit,false)
			unit.motion.cancel()
			if unit.has("dash"):
				unit.dash.cancel()
				unit.erase("dash")
			unit.point = event.spawn
			unit.motion.facing = event.direction
		else:
			if not event.has("stop"):
				MonsterAction.interrupt(unit)
			if event.has("direction") and event.has("from"):
				unit.motion.facing = event.direction
			unit.point = unit.motion.redirect(terrain,unit.point,event)
	# The targeting code must see the position displayed this frame.
	var current := units
	for id in creatures:
		var unit:Dictionary = creatures[id]
		advance_creature(unit,units[id][13],dt,display_queue.due(id))
		unit.conditions.opacity.sample(now,unit.point,terrain.zones(),terrain.side(),unit.motion.interpolating())
		unit.tint = unit.conditions.tint()
		if int(unit.point.x)==units[id][6] and int(unit.point.y)==units[id][7]:
			continue
		if is_same(current,units):
			current = units.duplicate()
		current[id] = units[id].duplicate()
		current[id][6] = int(unit.point.x)
		current[id][7] = int(unit.point.y)
	session_data.monsters = current

func trails_enabled() -> bool:
	return render_rate>40 and display[12]==0

func creature_blink(unit:Dictionary,event:Dictionary):
	if event.point==unit.point or not event.point.is_finite() or not is_finite(event.duration):
		return
	var dash := CharacterTravel.new()
	if unit.has("dash"):
		unit.dash.cancel()
		unit.erase("dash")
	MonsterAction.interrupt(unit)
	if dash.receive(event,unit.point,unit.motion,trails_enabled() and display[7]==0):
		unit.dash = dash
		unit.animation_serial = unit.get("animation_serial",0)+1
		unit.action = "wound" if dash.dragged else "normalrun"
		unit.phase = 0.0

func advance_creature(unit:Dictionary,speed_value:int,dt:float,due:=true):
	unit.conditions.refresh(dt,due)
	if unit.has("dash"):
		var dash = unit.dash
		unit.point = dash.advance(unit.point,unit.motion,dt,unit.conditions.stunned())
		if dash.flying:
			unit.phase = dash.age/dash.duration
			return
		unit.erase("dash")
	if not MonsterAction.advance(unit,dt,due):
		return
	unit.running = false
	if unit.motion.path and unit.conditions.move_allowed():
		var old:Vector2 = unit.point
		unit.point = unit.motion.advance(terrain,old,Vector2.ZERO,speed_value,0,dt)
		unit.running = unit.point!=old or (dt>0 and speed_value>0 and unit.motion.interpolating())
		if unit.running:
			unit.left = 0.0
	if due and unit.left<=0:
		var action := "normalrun" if unit.running else ("fightstand" if unit.fight>0 else "normalstand1")
		if action!=unit.action:
			unit.phase = 0.0
		unit.action = action
		unit.period = Motion.cycle_ms(speed_value)*0.001 if unit.running else 1.0
	unit.phase = fposmod(unit.phase+dt/unit.period,1.0)

func steer(vitals:Dictionary,events:Array,data:Dictionary={}):
	stamina(vitals)
	apply_motion(events,data)

func apply_motion(events:Array,data:Dictionary={}):
	bot_headers = data.get("bot_headers",bot_headers)
	var population:Dictionary = data.get("population",{})
	for id in population.get("departed_npcs",[]):
		display_queue.npcs.remove(id)
	for id in population.get("departed_points",[]):
		display_queue.gathering.remove(id)
	if data.has("gather_points") and population.has("units"):
		display_queue.gathering.sync(data.gather_points)
	if online and (not alive)!=leader_action.dead:
		leader_action.advance(0,alive,false,false,false,motion.facing,0)
		motion.cancel()
		striking = false
	if not alive:
		posture.cancel()
	for event in events:
		if event.has("monster"):
			continue
		if event.has("peer"):
			update_player(event)
		elif event.has("revive"):
			revive_leader(event,data)
		elif event.has("stand_for_transfer"):
			stand_for_transfer()
		elif event.has("flight") or event.has("posture"):
			if alive and posture.receive(event,hero,motion,trails_enabled()):
				if posture.blink and not posture.dragged:
					leader_action.run_attack()
				seeking = 0
				striking = false
				casting.chasing = -1
				casting.stop_quest()
				pad.clear_motion()
		elif event.has("relocate"):
			seeking = 0
			vendor = 0
			motion.cancel()
			motion.held = false
			ground.reset()
			pad.clear_motion()
			posture.cancel()
			casting.stop_quest()
			casting.chasing = -1
			casting.pending = -1
			hero = event.relocate
			conditions.opacity.depth = 0.0
			motion.facing = event.direction
			pad.octant = posmod(event.direction,8)
		elif event.has("spectator_position"):
			# The watched bot reports where it stands. Pull back only on a large drift.
			if not motion.path and hero.distance_to(event.spectator_position)>=event.get("limit",SPECTATOR_DRIFT):
				hero = event.spectator_position
		elif event.has("spectator_target"):
			casting.selected = event.spectator_target
		elif event.has("continue_from"):
			# The page opened while the bot was on its way (#245).
			seeking = 0
			posture.cancel()
			hero = motion.resume(terrain,event)
			camera.reset()
		elif event.has("resident"):
			resident_opacity.changes[event.resident] = event.concealed
		elif event.has("concealed"):
			conditions.opacity.concealed = event.concealed
		elif event.has("condition"):
			if alive:
				var forced:Dictionary = conditions.change(event.condition,hero,motion)
				if forced:
					posture.receive(forced,hero,motion,trails_enabled())
					striking = false
					pad.clear_motion()
		else:
			seeking = 0
			posture.cancel()
			hero = motion.redirect(terrain,hero,event)
			if event.has("stop") and hero==event.stop:
				conditions.opacity.depth = 0.0

func stamina(vitals:Dictionary):
	role_level = vitals.get("level",0)
	female = vitals.get("sex",0)==1
	var image:Dictionary = visuals.portraits.get(str(vitals.get("portrait",0)),{})
	portrait = image.get("SpriteName","Female_1" if female else "Male_1")
	if vitals.is_empty():
		motion.stamina(0,0)
	else:
		motion.stamina(vitals.values[2],vitals.limits[2])

const WorldClick = preload("world_click.gd")
var ground := preload("ground_press.gd").new()
var role_touches := {}
var players := {}
var wardrobe = preload("wardrobe.gd").new()

func update_player(event:Dictionary):
	var id:int = event.peer
	if event.has("leave") or event.has("spawn"):
		vendors.erase(id)
	if event.has("leave"):
		release_actor(players,id)
	elif event.has("spawn"):
		release_actor(players,id)
		var walk = Motion.new()
		walk.facing = event.direction
		players[id] = {"combat_pose":RoleAction.spawned(),"posture":CharacterTravel.new(),"conditions":Conditions.new(),"motion":walk,"point":event.spawn,"title":event.name,"male":event.sex==0,
			"role_record":event.get("role_record"),"speed":event.speed,"hp":event.hp,"plain":false,"pose_set":"","action":"","age":0.0}
		display_queue.join_peer(id,sprite_index.is_bot(id,players[id],bot_headers))
	elif players.has(id):
		var other:Dictionary = players[id]
		if event.has("relocate"):
			other.posture.cancel()
			other.motion.cancel()
			other.motion.facing = event.direction
			other.point = event.relocate
			other.conditions.opacity.depth = 0.0
		elif event.has("arrival"):
			other.posture.cancel()
			other.motion.cancel()
			other.motion.facing = event.direction
			if event.has("from") and other.hp>0:
				other.point = other.motion.redirect(terrain,other.point,event)
			else:
				other.point = event.arrival
				if event.has("hp"):
					other.hp = event.hp
				other.posture.seated = event.action==CharacterTravel.SIT and other.hp>0
		elif event.has("flight") or event.has("posture"):
			if other.hp>0:
				if other.posture.receive(event,other.point,other.motion,trails_enabled()) and other.posture.blink and not other.posture.dragged:
					other.combat_pose.run_attack()
		elif event.has("concealed"):
			other.conditions.opacity.concealed = event.concealed
		elif event.has("condition"):
			if other.hp>0:
				var forced:Dictionary = other.conditions.change(event.condition,other.point,other.motion)
				if forced:
					other.posture.receive(forced,other.point,other.motion,trails_enabled())
		elif event.has("gear"):
			other.mounted = event.mounted
			other.plain = not event.mounted and event.gear.slice(0,4).all(func(item): return item<=0)
			other.pose_set = "Free" if other.plain else ""
			if visuals.has("parts"):
				var skin := Presentation.wardrobe(visuals.parts,items,other.male,event.gear,event.mounted)
				if other.has("skin") and other.skin!=skin and other.has("combat_pose"):
					other.combat_pose.gear_changed()
					stage.reload_glow(id,other.combat_pose.reload_wait.frame)
				other.skin = skin
				if event.has("forge") and visuals.has("glow"):
					var category:int = items.get(str(event.gear[1]),{}).get("Category",-1)
					other.glow = Presentation.style(visuals.glow,category,event.series,event.forge) if event.gear[1]>0 else {}
				if not other.mounted and skin.Rider.is_empty() and skin.Mantle.is_empty() and skin.Armor=="armor00" and skin.Head=="helm00":
					other.pose_set = {"kongshou":"Free","danshoujian01":"MeleeW"}.get(skin.Weapon,"")
					if skin.Weapon=="danshoujian01" and Presentation.glowing(other.get("glow",{})):
						other.pose_set = ""
		elif event.has("hp"):
			if other.hp<=0 and event.get("refresh",false):
				return
			if other.has("combat_pose") and (other.hp>0)!=(event.hp>0):
				other.combat_pose.reset()
			other.hp = event.hp
			if other.hp<=0:
				other.posture.cancel()
				other.motion.cancel()
		elif event.has("speed"):
			other.speed = event.speed
		else:
			other.posture.cancel()
			other.point = other.motion.redirect(terrain,other.point,event)
			if event.has("stop") and other.point==event.stop:
				other.conditions.opacity.depth = 0.0

func advance_players(dt:float,origin:Vector2,area:Rect2,real_dt:float=-1.0) -> Array:
	var visible_players := []
	var tick := dt if real_dt<0 else real_dt
	var now := Time.get_ticks_msec()
	for actor_id in players:
		var other:Dictionary = players[actor_id]
		var previous:Vector2 = other.point
		var walk = other.motion
		var due:bool = display_queue.due(actor_id)
		if other.hp>0:
			other.conditions.refresh(tick,due)
		var travel_action = other.posture
		var prefs:Array = display if display_queue.order.is_empty() else display_queue.settings(display_queue.PEER,actor_id,other,display)
		var airborne:bool = travel_action.flying
		if airborne or travel_action.seated or travel_action.pending:
			other.point = travel_action.advance(other.point,walk,dt if real_dt<0 else real_dt,other.conditions.stunned() or prefs[6]==1)
		if other.hp>0 and not airborne and other.conditions.move_allowed():
			other.point = walk.advance(terrain,other.point,Vector2.ZERO,other.speed,0,dt)
		var moving:bool = not airborne and (previous!=other.point or (dt>0 and other.speed>0 and walk.interpolating()))
		var combat_pose:RoleAction = other.get("combat_pose")
		if combat_pose:
			combat_pose.advance(dt if real_dt<0 else real_dt,other.hp>0,moving,other.get("mounted",false),
				airborne or travel_action.seated,walk.facing,other.conditions.active.get(Conditions.HURT,0.0),prefs[6]==1,other.conditions.stunned(),due)
		background.apply_opacity(actor_id,other.conditions.opacity,now,other.point,terrain.zones(),terrain.side(),moving or airborne)
		var where:Vector2 = origin+other.point*Vector2(1,-1)
		if not area.has_point(where):
			stage.keep_glow(actor_id,other.get("glow",{}),prefs)
			continue
		var stall:String = vendors.get(actor_id,"")
		other.voice_hidden = prefs[6]==1
		if other.voice_hidden:
			travel_action.reset_view()
		if CharacterPose.hold(other,other.hp>0 and other.conditions.stunned(),prefs[6]==1):
			visible_players.append(CharacterPose.present(other,actor_id,where,stall))
			continue
		other.voice_pose = ""
		other.voice_cycle = 0
		if travel_action.blink or ((travel_action.seated or airborne) and not other.get("mounted",false)):
			var special := action_parts(travel_action,other.get("skin",{}),other.male,walk.facing,combat_pose,tick)
			if special:
				other.voice_pose = travel_action.sampled_pose
				other.voice_cycle = combat_pose.cycle.playback if travel_action.action()=="RunAttack" else travel_action.playback
				visible_players.append(CharacterPose.present(other,actor_id,where,stall,{"parts":special,"glow":other.get("glow",{})}))
				continue
			if travel_action.waiting and other.has("model_frame"):
				visible_players.append(CharacterPose.present(other,actor_id,where,stall))
				continue
		if combat_pose and combat_pose.pose and other.has("skin") and prefs[6]==0:
			var combat_key:String = wardrobe.select(other.skin,other.male,combat_pose.facing,combat_pose.pose,true)
			if combat_key:
				other.voice_pose = wardrobe.poses.get(combat_key,"")
				var pieces:Array = combat_pose.sample(wardrobe.cache[combat_key],combat_key)
				other.voice_cycle = combat_pose.playback
				visible_players.append(CharacterPose.present(other,actor_id,where,stall,{"parts":pieces,"glow":other.get("glow",{})}))
				continue
			if (wardrobe.pending or other.hp<=0) and other.has("model_frame"):
				if wardrobe.pending:
					combat_pose.hold()
				visible_players.append(CharacterPose.present(other,actor_id,where,stall))
				continue
		if other.hp<=0:
			continue
		# Flight updates the world position, but is not a walking cycle.
		# On landing request the idle set directly, even after a large step.
		if other.pose_set.is_empty():
			if not other.has("skin"):
				continue
			var stance := "NormalStand" if not moving else ("Walk" if walk.walking else "Run")
			var outfit:String = wardrobe.select(other.skin,other.male,walk.facing,stance,true)
			if outfit:
				other.last = outfit
			var frames:Array = wardrobe.held(other.get("last",""))
			if not frames and wardrobe.pending and other.has("model_frame"):
				# A peer can land before its idle set has been requested.
				visible_players.append(CharacterPose.present(other,actor_id,where,stall))
				continue
			if frames:
				var period:float = 1000.0 if stance=="NormalStand" else Motion.cycle_ms(other.speed)
				var loop = combat_pose.cycle
				var frame:int = mini(loop.shown,frames.size()-1)
				if outfit:
					frame = loop.sample(tick,outfit,walk.facing,frames.size(),period/1000.0,stance!="NormalStand")
					other.action = stance
					if loop.audible:
						other.voice_pose = wardrobe.poses.get(outfit,"")
						other.voice_cycle = loop.playback
				visible_players.append(CharacterPose.present(other,actor_id,where,stall,{"parts":frames[frame],"glow":other.get("glow",{})}))
				continue
			# Hết chỗ cho hình trang phục thì hiện thân dựng sẵn, không để người đó vô hình (KiemTheMobile#364).
			if not wardrobe.crowded() and (wardrobe.pending or wardrobe.unavailable(other.skin,other.male,walk.facing,stance)):
				continue
		var body:String = other.pose_set if other.pose_set else "Free"
		var key:String = body+"NormalStand"
		if moving:
			key = body+("Walk" if walk.walking else "Run")
		if not other.male:
			key = "Female-"+key
		other.action = key
		var clip:Dictionary = base_clips[key]
		var span := Motion.cycle_ms(other.speed)/1000.0 if moving else 1.0
		var frame:int = combat_pose.cycle.sample(tick,key,walk.facing,clip.count,span,moving)
		if combat_pose.cycle.audible:
			other.voice_pose = key
			other.voice_cycle = combat_pose.cycle.playback
		var i := posmod(walk.facing,8)*int(clip.count)+frame
		visible_players.append(CharacterPose.present(other,actor_id,where,stall,{"player":key,"frame":i}))
	for peer in visible_players:
		var actor:Dictionary = players[peer.id]
		var pose:String = actor.get("voice_pose","")
		if pose and visuals.has("cues") and not actor.get("voice_hidden",false):
			var sound:String = Presentation.voice(visuals.cues,not actor.male,pose)
			if sound:
				peer.sound = sound
				peer.playback = pose+"/"+str(actor.voice_cycle)
		peer.mounted = players[peer.id].get("mounted",false)
		peer.lift = players[peer.id].posture.lift
		peer.trail = players[peer.id].posture.trail
	return visible_players

func schedule(id:int,server_ms:int) -> Dictionary:
	var activity = journal.schedule.get(str(id))
	if not activity:
		return {}
	return preload("calendar.gd").listing(activity,server_ms)

func quest_updates(events:Array,owner:=0,rate:=0.0) -> Array:
	var notices := []
	for event in events:
		if event.command==104:
			tasks.start(journal.tasks,event.tasks,event.history)
		else:
			if event.command==125:
				magic.decorate(owner,83,rate)
			elif event.command==139 and event.data[2]==-2:
				for row in tasks.active:
					if row[1]==event.data[0] and tasks.definitions.has(str(row[2])):
						magic.decorate(owner,85,rate)
						break
			var message:String = tasks.receive(event)
			if not message.is_empty():
				notices.append(message)
	if events or (tracked and (tracker_level!=role_level or tracker_map!=map_id)):
		tracker_level = role_level
		tracker_map = map_id
		tracked = preload("mini_tasks.gd").build(tasks,role_level,items,journal.get("names",{}),
			tables.get("maps",{}),destinations,map_id,markers)
	return notices

var seeking := 0
var objective := {}
var quest_resident = preload("quest_resident.gd").new()
var role_level := 0
var reached := 0
var gathering = preload("gathering.gd").new()
var hunt = preload("hunt.gd").new()

func book_detail(id:int) -> Dictionary:
	var detail:Dictionary = tasks.detail(id,role_level,items,icons)
	if detail:
		detail.objective = preload("task_box.gd").objective(tasks,id,detail.done,
			items,journal.get("names",{}),tables.maps,destinations,map_id,markers)
	return detail

func follow_book(id:int) -> Dictionary:
	if not online or frozen or not alive or striking or not pad.intent.is_zero_approx():
		return {}
	if not conditions.steer_allowed():
		return {"warning":"Bạn đang bị trạng thái khống chế, không thể di chuyển!"}
	var goal:Dictionary = book_detail(id).get("objective",{}).get("goal",{})
	if not goal:
		return {}
	if goal.has("point"):
		return quest_leg(goal.point,navigate_link(map_id,goal.point))
	return begin_objective(goal,id)

func follow_mini(id:int,db:int) -> Dictionary:
	if not online or not alive or striking or not pad.intent.is_zero_approx():
		return {}
	for item in tracked:
		if item.id!=id or item.db!=db or not item.goal:
			continue
		var goal:Dictionary = item.goal.duplicate()
		clear_hunt()
		if goal.has("point"):
			return quest_leg(goal.point,navigate_link(map_id,goal.point))
		return begin_objective(goal,id)
	return {}

func follow(id:int) -> Dictionary:
	if not online or not alive or striking or not pad.intent.is_zero_approx():
		return {}
	return begin_objective(tasks.goal(id,role_level),id)

func begin_objective(goal:Dictionary,id:int) -> Dictionary:
	if goal.is_empty():
		return {}
	if combat.mode or skill_buttons.mode:
		interrupt_activity()
	clear_hunt()
	reached = 0
	quest_resident.reset()
	objective = goal
	objective.quest = id
	if goal.get("local_only",false):
		merchant.stop()
		trip.stop()
		motion.cancel()
		seeking = goal.id
		return {}
	if goal.type in ["monster","gather"]:
		var task:Dictionary = tasks.by_id(id)
		if task.has(1):
			objective.db = task[1]
	return navigate(goal.map,goal.id)

# Các map của một nhóm nơi đến; nhóm không có thì coi như đã tới nơi.
func village_maps(name:String) -> Array:
	return trip.group(name) if destinations.get(name,{}).has("maps") else [map_id]

func navigate(destination:int,npc:int) -> Dictionary:
	merchant.stop()
	trip.stop()
	seeking = 0
	motion.cancel()
	var goals:Array = [destination] if destination>0 else [map_id]
	if destination<0:
		goals = village_maps(str(destination))
	if not conditions.steer_allowed():
		return {"warning":"Bạn đang bị trạng thái khống chế, không thể di chuyển!"}
	if not goals.any(func(member): return int(member)==map_id):
		return travel_to_region(goals,npc)
	if npc==0 and objective.get("type")=="map":
		return {}
	return approach_objective(npc)

func travel_to_region(goals:Array,npc:int) -> Dictionary:
	var started:Dictionary = trip.start(inventory.entries,map_id,goals,npc)
	if started:
		return started
	var names := PackedStringArray()
	for member in trip.path():
		var label:String = tables.get("maps",{}).get(str(member),{}).get("Name",str(member))
		names.append("[%s]"%label)
	var first := progress({})
	first.quest_route = names
	return first

func touch_drop(point:Vector2) -> bool:
	if spectating:
		return false
	var id:int = loot.hit(point)
	if id<0:
		return false
	if not drops.has(id) or not loot.headers.has(id) or not is_same(loot.headers[id].row,drops[id]):
		return true
	if not online or not alive or is_flying() or loot.selling or frozen:
		return true
	if conditions.steer_allowed() and not striking and ready_to_move(Time.get_ticks_msec()):
		var sent:bool = not motion.path.is_empty() and not motion.departure and not motion.packet.has("path")
		motion.cancel()
		if sent:
			motion.packet = {"stop":Vector2i(hero),"direction":motion.facing}
		casting.chasing = -1
		ground.mark_target(Time.get_ticks_msec())
		loot.select(drops[id])
	return true

func take_drop(id:int) -> Dictionary:
	var order:Dictionary = loot.order(drops.get(id,{}),hero,terrain)
	if order.has("walk"):
		var route := walk_to(order.walk)
		if route.has("warning"):
			loot.cancel()
		return route
	return order

func finding_path() -> bool:
	return alive and online and not motion.path.is_empty() and (motion.navigating or seeking!=0 or trip.active())

func combat_indicator() -> int:
	if not online or not alive or frozen:
		return 0
	return skill_buttons.FARM if fighting_task() else skill_buttons.mode

# next_mode: 0 là tắt, kể cả lúc đang đánh quái nhiệm vụ.
func set_combat(next_mode:int,keep_stick:=false):
	interrupt_activity(keep_stick)
	skill_buttons.mode = next_mode
	if next_mode:
		combat.training = next_mode==skill_buttons.FARM
		camp.dry = false

func fighting_task() -> bool:
	if objective.get("farm_stopped",false):
		return false
	if alive and online and reached!=0 and objective.get("type")=="monster" and pad.intent.is_zero_approx():
		var task:Dictionary = tasks.by_id(reached,objective.get("db",-1))
		return not task.is_empty() and not tasks.ready(task)
	return false

func auto_inventory(session:Dictionary,now:int) -> Dictionary:
	if not merchant.fight or not session.get("auto_config") or frozen or loot.selling or session.get("has_stall",false) or is_flying():
		return {}
	if motion.path or striking or not ready_to_move(now) or casting.pending>=0 or casting.chasing>=0 or not conditions.steer_allowed():
		return {}
	var prefs:Dictionary = session.auto_config[2]
	if merchant.start(now,prefs,session.goods,map_id,hero,session.get("role",-1)):
		clear_hunt()
		var goals := village_maps("-1")
		if not goals.any(func(id): return int(id)==map_id):
			return merchant_route(goals)
		return merchant_action(now,session)
	var next:int = loot.nearest(now,hero,drops,items,session.goods,prefs,true,true,session.get("drop_slots"))
	if next>=0:
		ground.mark_target(now)
		motion.cancel()
		return take_drop(next)
	return {}

func camp_support(session:Dictionary,now:int) -> Dictionary:
	if not online or not alive or frozen or merchant.active or camp.busy() or not conditions.action_allowed():
		return {"invite":[]}
	if not session.get("auto_config") or session.get("has_stall",false) or loot.selling:
		return {"invite":[]}
	if fighting_task() or (skill_buttons.mode and not objective):
		return camp.support(now,session,items,display_queue.peers[0].ids)
	return {"invite":[]}

func auto_camp(session:Dictionary,now:int,fight:int) -> Dictionary:
	if not pad.intent.is_zero_approx() or is_flying() or frozen or loot.selling or session.get("has_stall",false):
		fight = 0
	if camp.mode!=fight:
		camp.reset(fight)
	if not fight:
		return {}
	var enabled:bool = session.auto_config.get(3,{}).get(5,false) if session.get("auto_config") else false
	var idle:bool = not motion.path and not striking and ready_to_move(now) and casting.pending<0 and casting.chasing<0 and conditions.steer_allowed()
	var order:Dictionary = camp.tick(now,enabled,idle,gathering.duration>0,hero,session.get("gather_points",{}),terrain,display_queue.gathering.ids if display_queue.gathering.ids else null)
	if order.has("walk") or order.has("collect"):
		ground.mark_target(now)
	if order.has("walk"):
		return walk_to(order.walk)
	if order.has("restart"):
		# The same restart is used after a successful gather in either mode.
		if fight>0:
			skill_buttons.mode = skill_buttons.FARM
			skill_buttons.next_attack = 0
			fight = skill_buttons.FARM
		camp.reset(fight)
		combat.start(fight,map_id,hero,now)
		clear_hunt()
		auto_target.reset()
		loot.pickup.clear_attempted()
	return order

func quest_action(session:Dictionary,now:int) -> Dictionary:
	drops = session.get("drops",{})
	if loot.approach>=0 and (not loot.current(drops) or not online or not alive or is_flying() or loot.selling or session.get("has_stall",false) or not pad.intent.is_zero_approx()):
		loot.cancel()
	if merchant.active:
		if not online or not alive or loot.selling or session.get("has_stall",false) or merchant.owner!=session.get("role",-1) or not session.goods is Array or not pad.intent.is_zero_approx() or not session.get("auto_config"):
			interrupt_activity()
			return {}
		return merchant_action(now,session) if conditions.action_allowed() else {}
	var fight:int = -reached if fighting_task() else (skill_buttons.mode if online and alive and not objective else 0)
	if combat.mode and combat.region!=map_id:
		skill_buttons.mode = 0
		if combat.mode<0:
			reached = 0
			clear_hunt()
		fight = 0
	if session.get("has_stall",false) or loot.selling or not alive:
		skill_buttons.mode = 0
		if fight<0:
			objective.farm_stopped = true
			clear_hunt()
		fight = 0
	if combat.mode!=fight:
		combat.reset()
		if fight:
			if spells and not spells.skill(1):
				interrupt_activity()
				return {"warning":"Dữ liệu kỹ năng tân thủ bị lỗi!"}
			if not session.get("auto_config"):
				interrupt_activity()
				return {"warning":"Chưa thiết lập chọn kỹ năng tự đánh!"}
			if fight<0:
				skill_buttons.mode = 0
				auto_target.reset()
			combat.start(fight,map_id,hero,now)
	if combat.return_at:
		var free:bool = online and alive and not frozen and not motion.path and not striking and not is_flying() and pad.intent.is_zero_approx()
		free = free and ready_to_move(now) and conditions.steer_allowed() and conditions.action_allowed() and casting.pending<0 and casting.chasing<0
		var step:Dictionary = combat.resume(now,fight,map_id,free)
		if step.has("centre"):
			var route := walk_to(step.centre)
			route.notice = step.notice
			return route
		return {}
	if now<combat.pause_until:
		return {}
	if fight!=merchant.fight:
		loot.pickup.clear_attempted()
		merchant.track(now,fight)
	if fight:
		loot.pickup.refresh(now)
	if not conditions.action_allowed():
		return {}
	if loot.approach>=0:
		if not motion.path and not striking and not frozen and conditions.steer_allowed() and ready_to_move(now):
			return take_drop(loot.approach)
		return {}
	if now<loot.blocked_until or (fight and casting.waiting):
		return {}
	var wood:Dictionary = auto_camp(session,now,fight)
	if wood or camp.busy():
		return {} if wood.has("restart") else wood
	if not reached:
		return auto_inventory(session,now) if pad.intent.is_zero_approx() else {}
	if not alive or not pad.intent.is_zero_approx() or not online:
		reached = 0
		clear_hunt()
		casting.chasing = -1
		return {}
	var current:Dictionary = tasks.by_id(reached,objective.get("db",-1))
	if current.is_empty():
		reached = 0
		clear_hunt()
		casting.chasing = -1
		motion.cancel()
		return {}
	if objective.type=="gather" and now<gathering.resume_at and gathering.approach<0:
		return {}
	var complete:bool = tasks.ready(current)
	if objective.type=="gather" and (gathering.pending_click() or now<gathering.resume_at):
		complete = false
	if objective.get("farm_stopped",false) and not complete:
		return {}
	if casting.chasing>=0:
		var target:Dictionary = session.monsters.get(casting.selected,{})
		if target.get(11)!=objective.id or not casting.eligible(target,session.camp):
			casting.chasing = -1
			casting.stop_quest()
			motion.cancel()
	var inventory_order:Dictionary = auto_inventory(session,now)
	if inventory_order or merchant.active or loot.approach>=0 or now<loot.blocked_until:
		return inventory_order
	var choice := {}
	if fight<0 and not complete:
		if frozen or is_flying() or motion.path or not ready_to_move(now) or striking or casting.pending>=0 or casting.chasing>=0 or now<hunt.next_attack:
			return {}
		choice = attack_choice(session,now,true)
		if not choice.has("id"):
			if not choice.has("dismount"):
				hunt.next_attack = now+combat.Intervals.LOOP
			return choice
	var radius:int = choice.get("radius",-1)
	var action:Dictionary = hunt.tick(now,complete,objective,targeting(session),hero,
		casting.pending>=0 or casting.waiting or striking or casting.chasing>=0,not motion.path.is_empty(),radius,
		map_id,choice.get("id",0))
	if objective.type=="gather" and not complete and hunt.report_at<0:
		var collect:Dictionary = gathering.tick(now,objective.id,hero,session.gather_points,
			not motion.path.is_empty() or casting.waiting or striking,terrain,display_queue.gathering.ids if display_queue.gathering.ids else null)
		if collect.has("walk") or collect.has("collect"):
			ground.mark_target(now)
		if collect.has("walk"):
			return walk_to(collect.walk)
		return collect
	if action.has("stop"):
		casting.stop_quest()
		motion.cancel()
		casting.chasing = -1
	elif action.has("report"):
		var id := reached
		reached = 0
		clear_hunt()
		var goal:Dictionary = tasks.goal(id,role_level)
		if not goal.is_empty():
			objective = goal
			objective.quest = id
			return navigate(goal.map,goal.id)
	elif action.has("attack") and choice.has("id"):
		casting.queue_quest(reached,objective.id,action.attack,choice.id)
	return {}

func progress(rejection:Dictionary,now:=Time.get_ticks_msec()/1000.0) -> Dictionary:
	if not trip.active():
		return {}
	if not pad.intent.is_zero_approx() or (online and not alive):
		trip.stop()
		return {}
	trip.rejected(map_id,rejection,now)
	var action:Dictionary = trip.tick(inventory.entries,map_id,hero,not motion.path.is_empty() or striking,now)
	if not trip.advanced():
		return action
	if not merchant.active and (combat.mode or skill_buttons.mode):
		combat.reset()
		skill_buttons.mode = 0
		skill_buttons.next_attack = 0
		auto_target.reset()
	var result := route_action(action)
	if not riding and inventory.first(10):
		result.quest_mount = true
	return result

func route_action(action:Dictionary) -> Dictionary:
	if action.has("destination"):
		return navigate_here(map_id,action.destination)
	if action.has("npc") and (action.npc>0 or objective.get("type")=="use"):
		return approach_objective(action.npc)
	if action.has("walk"):
		return walk_to(action.walk)
	if action.has("step"):
		for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN,Vector2.UP]:
			var result := walk_to(action.step+20*dir)
			if result.has("path"):
				return result
		return {}
	return action

func press_ground(event:InputEventScreenTouch,now:int):
	if spectating or not online or frozen or not state.has("origin") or not ground.schedule(event,now):
		return
	trip.stop()
	reached = 0
	objective = {}
	clear_hunt()

func check_ground(now:int,selling:bool) -> Dictionary:
	var screen:Vector2 = ground.take(now)
	if spectating or not screen.is_finite() or not online or frozen or is_flying() or not alive or not state.has("origin"):
		return {}
	if selling:
		return {"warning":"Trong trạng thái bán hàng không thể di chuyển!"}
	if not conditions.steer_allowed():
		return {"warning":"Đang trong trạng thái bị khống chế, không thể di chuyển!"}
	if not ready_to_move(now) or not pad.intent.is_zero_approx():
		return {}
	# Subtract translation before dividing to preserve exact cell boundaries.
	var target:Vector2 = ((screen+sway-position)/scale-state.origin)*Vector2(1,-1)
	ground.last = now
	trip.stop()
	camp.stop()
	reached = 0
	clear_hunt()
	casting.selected = -1
	casting.chasing = -1
	relations.target = 0
	sprite_index.marked = 0
	seeking = 0
	vendor = 0
	merchant.stop()
	var route:Dictionary = terrain.journey(hero,Vector2(Vector2i(target)),hero)
	if not route.path:
		return {"warning":"Vị trí đích không thể đến được!"}
	var packet:Dictionary = start_route(route)
	motion.marker = target
	motion.packet = {}
	return packet

func walk_to(point:Vector2) -> Dictionary:
	if is_flying():
		return {}
	if not conditions.steer_allowed():
		return {"warning":"Đang trong trạng thái bị khống chế, không thể thao tác!"}
	if terrain.walkable(point):
		var route:Dictionary = terrain.journey(hero,point,hero)
		if route.path:
			var packet:Dictionary = start_route(route)
			motion.packet = {}
			return packet
	return {"warning":"Vị trí đích không thể đến được!"}

func quest_leg(point:Vector2,route:Dictionary) -> Dictionary:
	if route.has("path"):
		motion.navigating = true
		if hero.distance_to(point)>=1000 and not riding and inventory.first(10):
			route.quest_mount = true
	return route

func approach_objective(code:int) -> Dictionary:
	quest_resident.reset()
	var kind:String = objective.get("type","npc")
	var category := "npc" if kind=="use" else kind
	if kind=="use":
		# Explicit remote coordinates do not require an NPC on the destination map.
		var cells:PackedStringArray = journal.tasks[str(objective.quest)].TargetPos.split("|")
		if cells.size()==2 and not cells.has("-1") and cells[0].is_valid_int() and cells[1].is_valid_int():
			var point := Vector2(int(cells[0]),int(cells[1]))*20
			return {} if hero==point else quest_leg(point,walk_to(point))
	var target:Vector2 = MapPoints.positions(markers,category).get(code,Vector2.INF)
	if target!=Vector2.INF:
		if kind=="use":
			target = (target/20).floor()*20
		if hero==target:
			seeking = code
			motion.cancel()
			return {}
		var result := walk_to(target)
		if result.has("path"):
			if objective.has("quest") or objective.get("from_map",false):
				quest_leg(target,result)
			seeking = code
		return result
	return {"warning":"Vị trí đích không thể đến được!"}

func arrival(now:int=Time.get_ticks_msec(),selling:=false) -> Dictionary:
	if not seeking:
		return {}
	var scene := stage.generation()
	if not alive or not online or not pad.intent.is_zero_approx() or quest_resident.interrupted(motion.path,scene):
		seeking = 0
		quest_resident.reset()
		return {}
	if not motion.path.is_empty():
		return {}
	var wanted := seeking
	seeking = 0
	if objective.type!="npc":
		if objective.type in ["monster","gather"]:
			clear_hunt()
			reached = 0
			casting.chasing = -1
			var id:int = objective.quest
			var task:Dictionary = tasks.by_id(id,objective.get("db",-1))
			var definition:Dictionary = tasks.definitions.get(str(id),{})
			if not task or not definition:
				return {}
			var kind := int(definition.TargetType)
			if objective.type=="monster":
				if kind not in [1,2] or objective.id<=0:
					return {}
			elif kind==7:
				if not tasks.ready(task):
					gathering.begin_quest(now)
			else:
				return {}
			objective.erase("farm_stopped")
			reached = id
		return {}
	var result:Dictionary = quest_resident.lookup(stage.rows(),wanted,hero,scene,objective.pickup,now)
	if result.has("wait"):
		seeking = wanted
		return {}
	if not result or result.has("warning"):
		return result
	if selling:
		return {"warning":"Trong trạng thái bán hàng không thể thao tác!"}
	if not conditions.steer_allowed():
		return {"warning":"Đang trong trạng thái bị khống chế, không thể thao tác!"}
	if frozen or striking or casting.waiting:
		return {}
	ground.mark_target(now)
	sprite_index.select_npc(result.get("npc",result.get("approach",0)))
	if result.has("npc"):
		if not conditions.action_allowed():
			return {}
		stage.watch(result.npc,hero,now)
		return result
	var goal:Vector2 = result.goal if terrain.walkable(result.goal) else result.fallback
	if not terrain.walkable(goal):
		return {}
	var route := walk_to(goal)
	if route.has("path") and motion.path:
		seeking = wanted
		quest_resident.resume(result.approach,scene,motion.path.back())
	return route

func describe_dialog(data:Dictionary) -> Dictionary:
	if data.has("close"):
		return data
	var entries := []
	for i in data.items.size():
		var item:Dictionary = data.items[i]
		var definition:Dictionary = items.get(str(item.id),{})
		if definition.is_empty():
			continue
		var key:String = definition.IconBundleDir+"/"+definition.Icon
		entries.append({"index":i,"source":{2:item.id,9:item.quantity,10:int(item.bound),12:100,13:int(definition.get("Series",-1))},"name":definition.Name,"quantity":item.quantity,
			"bound":item.bound,"icon":icons.get(key,[])})
	data.has_rewards = not data.items.is_empty()
	data.items = entries
	return data

func local_map() -> Dictionary:
	var row:Dictionary = tables.get("maps",{}).get(str(map_id),{})
	if not online or frozen or not row:
		return {}
	if not row.ShowMiniMap:
		return {"warning":"Ở đây không được sử dụng bản đồ khu vực!"}
	return {"id":map_id,"name":row.Name,"world":Vector2(row.Width,row.Height),"points":markers,"hero":hero}

func navigate_here(id:int,point:Vector2,selling:=false) -> Dictionary:
	if id!=map_id or not online or frozen:
		return {}
	if not terrain.walkable(point):
		return {"warning":"Vị trí này không đến được!"}
	if is_flying() or not alive:
		return {}
	if selling:
		return {"warning":"Trong trạng thái bán hàng không thể di chuyển!"}
	if not conditions.steer_allowed():
		return {"warning":"Đang trong trạng thái bị khống chế, không thể di chuyển!"}
	if striking or not ready_to_move(Time.get_ticks_msec()):
		return {}
	merchant.stop()
	var command := walk_to(Vector2(int(point.x),int(point.y)))
	if command.has("path"):
		casting.chasing = -1
		quest_resident.reset()
		motion.navigating = true
		trip.stop()
		seeking = 0
		reached = 0
		objective = {}
		clear_hunt()
	return command

func atlas_data() -> Dictionary:
	return {"colonies":tables.colonies,"cross":tables.cross,"atlas":tables.atlas,"maps":tables.maps,"current":map_id}

func navigate_link(id:int,point:Vector2) -> Dictionary:
	if not online or not alive or frozen or striking or not tables.maps.has(str(id)):
		return {}
	if not conditions.steer_allowed():
		return {"warning":"Bạn đang bị trạng thái khống chế, không thể di chuyển!"}
	motion.cancel()
	casting.chasing = -1
	trip.stop()
	if id==map_id:
		return navigate_here(id,point)
	var result := navigate_map(id)
	if trip.active():
		trip.set_target(point)
	return result

func navigate_map(id:int) -> Dictionary:
	merchant.stop()
	if not online or not alive or frozen or striking or not tables.maps.has(str(id)):
		return {}
	if id!=map_id and not conditions.steer_allowed():
		return {"warning":"Bạn đang bị trạng thái khống chế, không thể di chuyển!"}
	trip.stop()
	quest_resident.reset()
	seeking = 0
	reached = 0
	clear_hunt()
	objective = {}
	motion.cancel()
	if id==map_id:
		return {}
	return travel_to_region([id],0)

func navigate_contact(id:int,npc:int) -> Dictionary:
	merchant.stop()
	if not online or not alive or frozen or striking:
		return {}
	clear_hunt()
	reached = 0
	quest_resident.reset()
	objective = {"id":npc,"type":"npc","map":id,"pickup":false,"from_map":true}
	return navigate(id,npc)

func agenda(day:int,clock_ms:int,context:Dictionary={}) -> Dictionary:
	return preload("calendar.gd").day(journal.schedule,day,clock_ms,role_level,items,icons,context)

func activity_warning(id:int) -> String:
	return preload("calendar.gd").warning(journal.schedule[str(id)],role_level,
		alive and not loot.selling and conditions.steer_allowed())

func auto_choices(learned,faction:int,route:int,config:Dictionary={}) -> Dictionary:
	var equipped:Dictionary = inventory.first(3)
	var weapon:Dictionary = {} if equipped.is_empty() else items.get(str(equipped[2]),{"unknown":true})
	return Automation.choices(learned,spells.data.skills,effect_tables.icons,weapon,faction,route,items,inventory.entries,icons,config)

func update_auto(config:Dictionary):
	if not merchant.active and (skill_buttons.mode or fighting_task()):
		if auto_target.queued>=0 or casting.quest or combat.return_at:
			motion.cancel()
			casting.pending = -1
			casting.chasing = -1
		skill_buttons.mode = 0
		auto_target.reset()
		combat.reset()
		camp.reset(0)
		loot.pickup.clear_attempted()
	train_skills = Automation.applied(config[3][4],spells.data.skills)
	duel_skills = Automation.applied(config[1][11],spells.data.skills)
	# StopAutoFight clears both toggles before the settings handler reads them.
	# AutoQuest still waits for progress, including kills credited by the party.
	if fighting_task():
		clear_hunt()
		casting.chasing = -1
		objective.farm_stopped = true

func mount_warning() -> String:
	if not alive or not conditions.action_allowed():
		return "Bạn đang bị khống chế, không thể thay đổi trạng thái cưỡi!"
	if inventory.first(10).is_empty():
		return "Bạn chưa trang bị ngựa cưỡi!"
	return ""

var pk_value := 0
var relations = preload("relations.gd").new()
var nearby_ids := {}

func confirm_fight(intent:Dictionary) -> Dictionary:
	if not nearby_ids.has(intent.role):
		return {"warning":"Không tìm thấy người chơi tương ứng xung quanh!"}
	var rules:Dictionary = tables.get("rules",{}).get(str(map_id),{})
	if not rules.has("FreePK"):
		return {"warning":"Thiếu thiết lập bản đồ"}
	var increase:bool = not rules.FreePK and (intent.points<=0 or pk_value>0)
	var change := "sẽ" if increase else "không"
	var text := "Xác nhận tuyên chiến với %s? Giết đối phương %s làm tăng sát khí bản thân."%[intent.name,change]
	return {1:0,2:0,3:"Tuyên chiến",4:text,5:["1"],"fight":intent.role,
		"highlights":[[intent.name,"0acaff","Xác nhận tuyên chiến với ".length()],[change,"00ff00"]]}

func merchant_route(goals:Array) -> Dictionary:
	var result:Dictionary = trip.start(inventory.entries,map_id,goals,0)
	if result.has("warning"):
		merchant.stop()
	return result

func merchant_action(now:int,session:Dictionary) -> Dictionary:
	if trip.active() or motion.path or striking or casting.waiting:
		return {}
	var prefs:Dictionary = session.auto_config[2]
	if not prefs[8] and not merchant.returning:
		merchant.stop()
		return {}
	if merchant.target==Vector2.INF:
		merchant.aim(MapPoints.positions(markers,"npc").get(merchant.NPC,Vector2.INF))
		if merchant.target==Vector2.INF:
			merchant.stop()
			return {"warning":"Vị trí đích không thể đến được!"}
	if merchant.returning and merchant.home.map!=map_id:
		return merchant_route([merchant.home.map])
	if hero.distance_to(merchant.target)>10:
		var result := walk_to(merchant.target)
		if result.has("warning"):
			merchant.stop()
		return result
	if merchant.returning:
		# RestartAutoFarm keeps the quest filter and always restores farm
		# mode, even when the sale started in automatic PK.
		var previous:int = merchant.fight
		merchant.stop()
		if previous>0:
			skill_buttons.mode = skill_buttons.FARM
			skill_buttons.next_attack = 0
			previous = skill_buttons.FARM
		merchant.track(now,previous)
		loot.pickup.clear_attempted()
		auto_target.reset()
		return {}
	if not merchant.selling:
		merchant.collect(session.goods,items,rating,prefs[9],now)
	return merchant.tick(now,prefs,session.goods)

func effect_frames(points:Dictionary,hidden:bool,dt:float,hide_cast:bool) -> Array:
	if not magic.auras:
		return []
	var dead := {}
	var opacity := effect_opacity(dead)
	return magic.overlays(points,hidden,dt,hide_cast,opacity,dead,display_queue.current)

func effect_opacity(dead:Dictionary={}) -> Dictionary:
	var owners := {}
	for key in magic.auras:
		var id:int = key.x
		if id==local_actor:
			owners[id] = conditions.opacity.shown()
			if not alive:
				dead[id] = hero
		elif fallen.has(id) and (not players.has(id) or sprite_index.is_bot(id,players[id],bot_headers)):
			owners[id] = fallen[id].opacity.alpha
			dead[id] = fallen[id].point
		else:
			var actor:Dictionary = sprite_index.find(id,players,creatures,bot_headers)
			if actor.has("conditions"):
				owners[id] = actor.conditions.opacity.alpha
				if is_same(players.get(id),actor) and actor.hp<=0:
					dead[id] = actor.point
			elif actor:
				owners[id] = resident_opacity.tint(actor[1]).a
	return owners

func magic_points() -> Dictionary:
	var points := {}
	if local_actor>0:
		points[local_actor] = hero
	sprite_index.append_points(points,players,creatures,bot_headers)
	return points

func bindings(context:Dictionary) -> Dictionary:
	var equipped:Dictionary = inventory.first(3)
	var weapon:Dictionary = {} if equipped.is_empty() else items.get(str(equipped[2]),{"unknown":true})
	return Quick.editor(bar,context.aura,context.learned,spells.data.skills,weapon,
		context.faction,context.route,effect_tables.icons)

func quick_aura(key:String) -> Dictionary:
	if not spells:
		return {}
	var id := Quick.aura_id(key,spells.data.skills)
	if id<0:
		return {}
	var skill:Dictionary = spells.skill(id)
	return {"id":id,"icon":effect_tables.icons.get(skill.Icon,[]),"active":Quick.parsed_key(key.get_slice("_",1))==1}

func letter(state:Dictionary,context:Dictionary={}) -> Dictionary:
	const Bag = preload("bag_items.gd")
	if not state.get("detail",true):
		return state
	var slots := {}
	const Format = preload("tasks.gd")
	var goods := []
	var money := ""
	for row in state.letters:
		if row[1]!=state.selected or row[10]!=1:
			continue
		money = "Bạc khóa %s · Đồng khóa %s"%[Format.money(row[14]),Format.money(row[13])]
		if row[15]:
			for entry in row[15]:
				if items.has(str(entry[2])):
					var cell := describe_item(entry,entry[9])
					slots[goods.size()] = cell
					goods.append(cell)
				else:
					goods.append({"source":entry,"id":entry[2],"name":"#%d"%entry[2],"count":entry[9],"icon":[],"color":Color.WHITE})
		break
	if slots:
		Bag.decorate({"slots":slots},items,context)
		for cell in slots.values():
			cell.erase("actions")
	return state.merged({"attachments":goods,"money":money})

var vendor := 0
var vendors := {}

var own_stall := ""

func stalls(nearby:Dictionary,title:String=""):
	const Poses = preload("stall_poses.gd")
	if own_stall!=title:
		own_stall = title
		if alive:
			Poses.stop(posture,motion,not title.is_empty())
			pad.clear_motion()
	Poses.update(vendors,nearby,players)
	if vendor and (not vendors.has(vendor) or not alive or not pad.intent.is_zero_approx()):
		vendor = 0

func role_at(point:Vector2) -> int:
	if not online or frozen or not alive:
		return -1
	return WorldClick.role_at(to_local(point),state.get("players",[]),players,local_actor)

func press_role(event:InputEventScreenTouch) -> bool:
	var id := role_at(event.position)
	return WorldClick.press(role_touches,event,id,players.get(id))

func release_role(event:InputEventScreenTouch) -> int:
	if not role_touches.has(event.index):
		return -1
	var id := role_at(event.position)
	return id if WorldClick.release(role_touches,event,id,players.get(id)) else -1

func visit_vendor(id:int) -> Dictionary:
	if id==local_actor or not vendors.has(id) or not players.has(id) or not online or frozen or is_flying() or not alive:
		return {}
	if loot.selling or own_stall:
		return {"warning":"Trong trạng thái bán hàng không thể thao tác!"}
	if not conditions.steer_allowed():
		return {"warning":"Đang trong trạng thái bị khống chế, không thể thao tác!"}
	if not ready_to_move(Time.get_ticks_msec()) or not conditions.action_allowed():
		return {}
	ground.mark_target(Time.get_ticks_msec())
	var seller:Vector2 = players[id].point
	var target := preload("shop.gd").approach(hero,seller,terrain)
	if target.has("warning"):
		return target
	interrupt_activity()
	if target.has("open"):
		return {"seller":id}
	var route := walk_to(target.walk)
	if not route.has("warning"):
		vendor = id
	return route

func reached_vendor() -> int:
	if not vendor or motion.path:
		return 0
	var id := vendor
	vendor = 0
	if players.has(id) and hero.distance_to(players[id].point)<=50 and conditions.action_allowed():
		return id
	return 0

func share_location(draft:String,limit:int) -> Dictionary:
	var key := str(map_id)
	if not tables.maps.has(key):
		return {"warning":"Không tìm thấy bản đồ hiện tại!"}
	if tables.rules.get(key,{}).get("IsCopyScene",false):
		return {"warning":"Bản đồ hiện tại không cho phép lấy vị trí!"}
	var token := "@GOTO_%d_%d_%d"%[map_id,int(hero.x),int(hero.y)]
	if draft.to_utf16_buffer().size()/2+token.length()>=limit:
		return {"warning":"Độ dài tin nhắn đã vượt quá giới hạn!"}
	return {"token":token}
