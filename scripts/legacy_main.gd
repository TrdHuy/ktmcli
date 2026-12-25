extends Node

# app/main.gd trước đợt 3b, giữ làm chuẩn cho các bài so từng khung hình (test_client_app, test_game_module, test_ui_module).
# Game không chạy file này. Xóa khi đợt 5 thay các bài đó bằng test của từng module.
var flow = preload("res://src/flow/session_rules.gd").new()
var ui = preload("res://src/ui/view.gd").new()
var quick_items = preload("res://src/game/quick_items.gd").new()
var monster_pick = preload("res://src/game/monster_pick.gd").new()
var contact_pick = preload("res://src/game/contact_pick.gd").new()
var npc_shortcut = preload("res://src/game/npc_shortcut.gd").new()
var post = preload("res://src/game/camera/mobile.gd").new()
var game = preload("res://src/game/field.gd").new()
var input_windows = preload("res://src/game/input_windows.gd").new()
var submission = preload("res://src/game/submission.gd").new()
var level_up = preload("res://src/game/equip_level_up.gd").new()
var enhance = preload("res://src/game/enhance.gd").new()
var signet = preload("res://src/game/signet.gd").new()
var crystals = preload("res://src/game/crystals.gd").new()
var crafting = preload("res://src/game/crafting.gd").new()
var infra = preload("res://src/infra/services.gd").new()
var started := false
# Set while the startup network dialog waits for its only button.
var network_pending := false
var world_tab_open := false
var waiting := false
var previous := ""
var map_entry := preload("res://src/game/entry_gate.gd").new()
var server_ms := 0

func _ready():
	add_child(infra)
	var query:String = infra.browser_query()
	infra.perf.boot(query)
	ui.form.remember.visible = infra.accounts.supported()
	ui.form.opened.connect(func(): ui.form.prefill(infra.accounts.read()))
	add_child(post)
	post.world.add_child(game)
	add_child(ui)
	if OS.has_feature("qa_load_perf") and infra.perf.enabled:
		# Only panel lifecycle, never chat text or recipients.
		ui.chat.panel.visibility_changed.connect(func():
			print("QA_CHAT_OPEN" if ui.chat.panel.is_visible_in_tree() else "QA_CHAT_CLOSED"))
		ui.profile.panel.visibility_changed.connect(func():
			print("QA_PROFILE_OPEN" if ui.profile.panel.is_visible_in_tree() else "QA_PROFILE_CLOSED"))
		ui.profile.picker.visibility_changed.connect(func():
			print("QA_PICKER_OPEN" if ui.profile.picker.is_visible_in_tree() else "QA_PICKER_CLOSED"))
		ui.profile.picker.scroll.get_v_scroll_bar().value_changed.connect(func(offset):
			if offset>0 and ui.profile.picker.is_visible_in_tree():
				print("QA_PICKER_SCROLLED"),CONNECT_ONE_SHOT)
	game.trip.diagnostics = infra.trace_portals()
	var config:Dictionary = flow.config(infra.origin())
	# The host page chooses spectator mode before the content check starts.
	if flow.watch(infra.watch_request())=="watch":
		game.spectating = true
		ui.read_only()
		print("WATCH_MODE")
	var initial:Dictionary = infra.first_screen(config.app_version)
	ui.first_screen.present(initial)
	infra.perf.mark("first_screen")
	ui.form.login_logo.texture = initial.get("role_intro_logo.png")
	ui.client_dialog.frame.decorate(initial.get("role_intro_dialog.png"))
	var reachability := network_state()
	print("NETWORK_STATUS ",reachability)
	var network := preload("res://src/flow/network_gate.gd").dialog(reachability)
	if network:
		network_pending = true
		ui.client_dialog.present(network)
	else:
		infra.start_update(config)

# Ba việc bài so chặn lại: đọc loại mạng của máy, mở cửa hàng, thoát.
func network_state() -> String:
	return preload("res://src/infra/device.gd").new(infra).reachability()

func open_store(url:String):
	OS.shell_open(url)

func leave_game():
	get_tree().quit()

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and game:
		game.pause()
		game.role_touches.clear()
		game.ground.reset()
		game.loot.touches.clear()
		monster_pick.touches.clear()
		game.skill_buttons.fingers.clear()
		contact_pick.clear()

func forget_click(index:int):
	game.role_touches.erase(index)
	game.loot.touches.erase(index)
	monster_pick.touches.erase(index)
	contact_pick.touches.erase(index)

func _input(event):
	if flow.spectating:
		return
	# A Control can consume the press before _unhandled_input sees it.
	if event is InputEventScreenTouch:
		# Release the owning finger even if a Control consumes the event.
		if event.index==game.pad.owner_finger and (event.canceled or not event.pressed):
			game.pad.clear_motion()
		game.ground.observe(event)
		if event.index in game.skill_buttons.fingers:
			var cancelled:bool = event.canceled or event.pressed or not game.online or not ui.bottom.showing_skills()
			handle_skill_button(game.skill_buttons.release(event.index,ui.quick_at(event.position),cancelled))
			if not event.pressed:
				get_viewport().set_input_as_handled()
				return
		if event.pressed or event.canceled:
			forget_click(event.index)
		elif event.index in contact_pick.touches or event.index in game.role_touches or event.index in game.loot.touches or event.index in monster_pick.touches:
			if ui.layers.blocks_release(event.position):
				forget_click(event.index)

func over_world_controls(point:Vector2) -> bool:
	var view := get_viewport().get_visible_rect().size
	if ui.radar.hits_map(point,view):
		return true
	if ui.quick_at(point)>=0 or ui.bag_at(point):
		return true
	for hit in ui.hud.effect_hits:
		if hit[0].has_point(point):
			return true
	return game.pad.over_controls(point,view,game.pad_margin)

func _unhandled_input(event):
	if flow.spectating or ui.admin_visible():
		return
	if not started or ui.cover.visible or not ui.in_scene:
		return
	if ui.resource_bonus.box.visible or ui.level_up.visible or ui.enhance.visible or ui.signet.visible or ui.quick_items.picker.visible or ui.warehouse.visible or ui.submission.visible or ui.crystals.visible or ui.crafting.panel.visible or ui.profile.panel.visible or ui.book.panel.visible or ui.shells.panel.visible or ui.rounds.visible or ui.draw_panel.visible or ui.prayer.panel.visible or ui.board.chart.visible or ui.trade.visible or ui.stalls.visible or ui.shop.visible or ui.skill_tree.panel.visible or ui.hotkeys.visible or ui.tokens.panel.visible or ui.welfare.panel.visible or ui.guild.panel.visible or ui.family.panel.visible or ui.mail.panel.visible or ui.friends.panel.visible or ui.bag.visible or ui.local_map.visible or ui.client_dialog.visible or ui.offline.visible or ui.challenge.visible or ui.revival.visible or ui.message_box.visible or ui.pin_box.visible or ui.chat.panel.visible or ui.auto_panel.panel.visible or ui.settings.panel.visible or ui.agenda.panel.visible or ui.item_details.visible or ui.inspection.visible or ui.people.panel.visible or ui.team.panel.visible or ui.team.dialog.visible or ui.access.modal.visible:
		return
	if event is InputEventScreenTouch and event.pressed:
		if ui.radar.hits_map(event.position,get_viewport().get_visible_rect().size):
			if game.online:
				open_local_map()
			else:
				infra.toggle_trial()
			return
		if game.online and ui.bottom.blocks_attack(event.position,get_viewport().get_visible_rect().size,game.pad_margin) and not ui.bag_at(event.position):
			return
		if game.online and ui.inspect_effect(event.position):
			return
		if game.online and ui.bag_at(event.position):
			return
		var slot:int = ui.quick_at(event.position)
		if game.online and slot>=0 and not event.canceled:
			if slot==0:
				monster_pick.stop()
			game.skill_buttons.press(event.index,slot,skill_on_button(slot))
			return
		if game.online and not game.is_flying() and not over_world_controls(event.position):
			if game.press_role(event) or game.loot.press(event) or contact_pick.press(game,event):
				return
		if game.online and monster_pick.press(game,event):
			return
		if game.online and not over_world_controls(event.position):
			game.press_ground(event,Time.get_ticks_msec())
	if event is InputEventScreenTouch and not event.pressed and game.online:
		if over_world_controls(event.position):
			forget_click(event.index)
		if contact_pick.release(game,event):
			npc_shortcut.approaching = 0
			return
		var role:int = game.release_role(event)
		if role>=0:
			focus_role(role)
			return
	if event is InputEventScreenTouch and not event.pressed and game.online and game.loot.release(event):
		if game.alive and not game.frozen and not game.is_flying():
			if game.loot.selling:
				ui.notice("Trong trạng thái bán hàng không thể thao tác!")
			elif not game.conditions.steer_allowed():
				ui.notice("Đang trong trạng thái bị khống chế, không thể thao tác!")
			else:
				game.touch_drop(event.position)
				if game.motion.packet.has("stop"):
					send_motion(game.take_movement())
		return
	if event is InputEventScreenTouch and not event.pressed and monster_pick.release(game,event):
		ui.nearby.target.clear()
		return
	game.accept(event)

func send_motion(packet:Dictionary):
	if not packet.get("held_for_pose",false):
		infra.perform("motion",packet)

func quest_feedback(packet:Dictionary):
	if packet.has("quest_route"):
		ui.chat.preview.quest_path(packet.quest_route)
	if packet.get("quest_mount",false):
		infra.perform("mount",{})

func skill_on_button(slot:int) -> int:
	if slot==5:
		return ui.hud.state.get("aura",{}).get("id",-1)
	var slots:Array = ui.hud.state.get("bar",[])
	return slots[slot].get("id",-1) if slot>=0 and slot<slots.size() else -1

func handle_skill_button(action:Dictionary):
	if flow.spectating or not action or not game.online or game.frozen or ui.cover.visible:
		return
	if action.has("edit"):
		ui.hotkeys.open(game.bindings(auto_context))
	elif action.has("settings"):
		ui.auto_panel.open(auto_options,game.auto_choices(auto_context.learned,auto_context.faction,auto_context.route,auto_options))
	elif action.has("mode"):
		monster_pick.stop()
		game.toggle_combat(action.mode)
	elif action.skill==skill_on_button(action.slot):
		if action.slot==5:
			infra.perform("toggle_aura",{})
		elif action.slot<game.bar.size() and game.bar[action.slot]==action.skill:
			var notice:String = game.queue_cast(action.slot,action.directional)
			if notice:
				ui.notice(notice)

var auto_options := {}
var auto_context := {}
var bonus_progress := {}
var bonus_epoch := 0

func refresh_bonus(award):
	if award==null:
		cancel_bonus()
		return
	if ui.resource_bonus.state.phase!="closed":
		if not award.get(1,false) and ui.resource_bonus.state.phase=="done":
			cancel_bonus()
		return
	bonus_epoch += 1
	var epoch := bonus_epoch
	var result:Dictionary = await infra.bonus_listing(game.tables.maps)
	if epoch!=bonus_epoch:
		return
	if not result.has("missing"):
		ui.notice("Không thể kiểm tra danh sách bản đồ cần tải.")
		return
	var gear := {}
	if award.get(2) is Array:
		for entry in award[2]:
			var id := int(entry.get(1,0))
			var item:Dictionary = game.items.get(str(id),{})
			if item.get("IsEquip",false):
				var score:Dictionary = game.rating.calculate(item,0,{})
				gear[id] = {"tier":clampi((int(score.get("StarLevel",0))-11)/2,0,4),
					"blocked":not preload("res://src/game/bag_items.gd").eligible(item,item_context())}
	ui.resource_bonus.receive(award,result.missing,game.items,game.icons,ui.hud.textures,gear)

func cancel_bonus():
	bonus_epoch += 1
	bonus_progress = {}
	infra.clear_bonus()
	ui.resource_bonus.dismiss()

func item_context() -> Dictionary:
	var context := auto_context.duplicate()
	context.sex = int(game.female)
	context.reserve = ui.profile.gear.reserve.button_pressed
	context.factions = game.visuals.get("factions",{})
	context.fallback_icon = game.icons.get("Icon/EquipIcon1.unity3d/hoicham",[])
	return context

# Explicit only. The reference has both automatic welcome calls disabled.
func show_welcome():
	ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").welcome(),infra.welcome_art())

func show_bag():
	ui.open_bag(preload("res://src/game/bag_items.gd").decorate(game.bag(),game.items,item_context()))

func finish_voice():
	var panel = ui.chat.voice
	panel.record.set_pressed_no_signal(false)
	panel.record.text = "Ghi âm"
	panel.completed(infra.recorder.stop_recording())

func exchange_voice(intent:Dictionary):
	var notice:String = await infra.exchange_voice(intent)
	if notice:
		ui.notice(notice)

func handle(intent:Dictionary):
	var op:String = flow.decide(intent)
	if intent.has("submit_revision") and not ui.submission.accepts(intent):
		return
	if intent.has("dialog_revision"):
		if not ui.dialogue.visible or intent.dialog_revision!=ui.dialogue.revision:
			return
		if op=="answer":
			ui.dialogue.select_from_card(intent)
			return
	if op in ["welfare","people","territories","guild"]:
		ui.query_progress.begin(intent)
	if flow.spectating and spectator_panel(op,intent):
		return
	match op:
		"bonus_claim":
			if ui.resource_bonus.state.can_claim and ui.resource_bonus.state.phase=="done":
				infra.perform(op,intent)
		"bonus_map":
			var progress := {"token":intent.token}
			bonus_progress = progress
			var outcome:String = await infra.download_bonus_map(intent.id,progress)
			if bonus_progress.get("token")==intent.token:
				bonus_progress = {}
				ui.resource_bonus.finish(intent.token,outcome)
		"top_function":
			match intent.action:
				"shop":
					infra.perform("shop",{"op":"shop","action":"catalog"})
				"shells":
					ui.shells.request(0)
				"first_recharge","welfare":
					ui.welfare.open_window(intent.action=="first_recharge",ui.hud.textures)
				"agenda":
					ui.agenda.select(0)
				"rank":
					ui.people.choose("rank",{})
				"prayer":
					ui.prayer.request(0)
		"bag_action":
			if intent.get("profile",false) and ui.profile.panel.visible:
				ui.profile.gear.act(intent,ui.chat.last_private)
			elif intent.get("warehouse",false) and ui.warehouse.visible:
				ui.warehouse.act(intent)
			elif ui.bag.visible:
				ui.bag.act(intent,game.alive and game.conditions.action_allowed(),ui.chat.last_private)
		"bag_modify","use_items":
			if intent.get("action","") in ["unequip","split"] or (game.alive and game.conditions.action_allowed()):
				infra.perform(op,intent)
		"inspect_item":
			var context := item_context()
			context.spells = game.spells.data if game.spells else {}
			context.reputation = game.tables.get("reputation",[])
			context.mantles = game.tables.get("mantles",[])
			context.owned = game.inventory.entries
			var comparison:Dictionary = game.rating.comparison(intent.row,game.inventory.worn,game.items,context)
			context.generated = infra.item_rolls([intent.row,comparison])
			var card:Dictionary = game.rating.details(intent.row,game.inventory.worn,game.items,game.symbols,context,intent.get("shop",{}),intent.get("actions",[]))
			if card:
				ui.npc_preview = intent.has("dialog_revision")
				ui.submission.preview = intent.has("submit_revision")
				ui.item_details.display(card,game.icons,ui.hud.textures)
		"role_back","role_exit":
			await infra.perform(op,intent)
			if op=="role_exit":
				leave_game()
		"exit_game":
			leave_game()
		"reconnect":
			ui.offline.display("")
			# A synchronous refusal never reaches the phase-change observer.
			var phase:String = await infra.reconnect(intent)
			if phase=="disconnected" and previous==phase:
				ui.offline.display(phase)
		"retry_scene_pack":
			infra.retry_scene_pack(intent.serial)
		"answer_app_update":
			if not started:
				var action := preload("res://src/flow/store_update.gd").answer(
					flow.config(infra.origin()),OS.get_name(),infra.get_update_status(),intent)
				if action.get("quit",false):
					if not action.store.is_empty():
						open_store(action.store)
					leave_game()
		"answer_network":
			if not started and network_pending:
				network_pending = false
				if intent.accepted:
					infra.start_update(flow.config(infra.origin()))
				else:
					leave_game()
		"answer_update":
			if not started and infra.answer_update(intent.accepted) and not intent.accepted:
				leave_game()
		"retry":
			if infra.get_update_status().reason in ["loading_image","missing_pack","pack_exhausted"]:
				leave_game()
			else:
				infra.start_update(flow.config(infra.origin()))
		"outfit":
			ui.outfit_status("Đang tải…",true)
			var outfit:Dictionary = await infra.request_outfit()
			if not outfit.is_empty():
				game.equip(outfit)
				print("OUTFIT_READY")
			ui.outfit_status("Đã đổi" if not outfit.is_empty() else "Thử lại",false)
		"book":
			ui.book.show_list(game.tasks.chain(0),game.tasks.chain(5))
		"quest_detail":
			if intent.get("mini",false):
				var result:Dictionary = game.follow_mini(intent.id,intent.db)
				quest_feedback(result)
				if result.has("warning"):
					ui.notice(result.warning)
				elif result.has("goal"):
					infra.perform("travel",result)
				elif result.has("path"):
					send_motion(result)
				return
			if not ui.book.panel.visible:
				return
			if intent.get("follow",false):
				if ui.book.selected.get("id")!=intent.id:
					return
				var route:Dictionary = game.follow_book(intent.id)
				quest_feedback(route)
				if route.has("warning"):
					ui.notice(route.warning)
				elif route.has("goal"):
					infra.perform("travel",route)
				elif route.has("path"):
					send_motion(route)
			else:
				ui.book.show_detail(game.book_detail(intent.id))
		"abandon":
			if game.tasks.active.any(func(t): return t[1]==intent.db and t[2]==intent.id):
				infra.perform(op,intent)
		"open_bag":
			if game.online and ui.bottom.visible_key("bag") and not ui.bottom.disabled_key("bag"):
				game.pause()
				show_bag()
		"submit_editor":
			if ui.admin_visible():
				infra.perform(op,intent)
		"open_admin":
			ui.request_admin()
		"lock_move":
			game.lock_move = not game.lock_move
			ui.notice(ui.bottom.set_locked(game.lock_move))
		"jump","sit":
			var request:Dictionary = preload("res://src/game/stance.gd").prepare(
				game,op=="jump",auto_context.get("learned"),game.loot.selling,game.is_seated(),game.is_flying())
			if request.has("warning"):
				ui.notice(request.warning)
			elif request:
				infra.perform("cast" if op=="jump" else "sit",request)
		"mount":
			var warning:String = game.mount_warning()
			if warning:
				ui.notice(warning)
			else:
				infra.perform(op,intent)
		"auto_panel":
			ui.auto_panel.open(auto_options,game.auto_choices(auto_context.learned,auto_context.faction,auto_context.route,auto_options))
		"save_auto":
			game.update_auto(intent.values)
			infra.perform(op,intent)
			ui.notice("Lưu thiết lập tự đánh thành công!")
		"settings":
			ui.settings.open(game.display)
		"confirm_quit":
			if ui.settings.panel.visible:
				ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").message(
					"Xác nhận thoát khỏi Game?","Thoát Game",{"op":"settings_quit"},{}))
		"settings_quit":
			if ui.settings.panel.visible:
				leave_game()
		"save_settings":
			game.apply_display(intent.values)
			infra.perform("save_settings",{"text":game.display_text()})
			ui.notice("Lưu thiết lập hệ thống thành công!")
		"agenda":
			ui.agenda.show_day(game.agenda(intent.day,server_ms,item_context()),ui.hud.textures)
		"select_peer":
			if game.players.has(intent.role) and game.nearby_ids.has(intent.role):
				focus_role(intent.role)
				if intent.enemy:
					ui.notice("Chọn mục tiêu %s"%game.nearby_ids[intent.role][2])
		"whisper":
			ui.chat.whisper(intent.name)
		"fight":
			if intent.get("confirmed"):
				infra.perform(op,intent)
			else:
				var confirmation:Dictionary = game.confirm_fight(intent)
				if confirmation.has("warning"):
					ui.notice(confirmation.warning)
				else:
					ui.message_box.present(confirmation)
		"shells":
			var packet:Dictionary = shells.request(intent.action,intent.bet)
			if packet:
				infra.perform(op,packet)
				if packet.action:
					show_shells(false)
			elif shells.warning:
				ui.notice(shells.warning)
		"draw":
			var order:Dictionary = drawing.request(intent.action,intent.method)
			if order:
				infra.perform(op,order)
				ui.draw_panel.display(drawing.view())
			elif drawing.warning:
				ui.notice(drawing.warning)
		"trade":
			var warning:String = intent.get("warning","")
			if intent.get("action",0) in [5,6]:
				warning = ui.trade.item_warning(intent)
			if warning:
				ui.notice(warning)
			else:
				infra.perform(op,intent)
		"stall":
			if intent.has("review"):
				ui.stalls.review(intent)
				return
			if intent.action==1 and not game.riding:
				ui.bag.hide()
			if intent.has("warning"):
				ui.notice(intent.warning)
				return
			infra.perform(op,intent)
		"tree":
			change_tree(intent)
		"hotkey":
			var value := preload("res://src/game/quickbar.gd").assign(game.bar,auto_context.aura,intent.index,intent.id)
			if value:
				infra.perform(op,value)
				if value.has("keys"):
					game.shortcuts = value["keys"]
					# Assignment/reset keeps the chosen IDs. Weapon substitution is a reload step.
					game.bar = preload("res://src/game/quickbar.gd").saved_slots(game.shortcuts)
				if value.has("aura"):
					game.skill_buttons.aura_reset = intent.index==-1
					auto_context.aura = value.aura
				ui.hotkeys.refresh(game.bindings(auto_context),intent.index)
		"submission":
			submit_items(intent)
		"level_up_item":
			if ui.level_up.visible:
				ui.level_up.events.append(intent)
		"enhance_item":
			if ui.enhance.visible:
				ui.enhance.events.append(intent)
		"signet_item":
			if ui.signet.visible:
				ui.signet.events.append(intent)
		"crystals":
			change_stones(intent)
		"production":
			produce(intent)
		"people":
			if intent.action=="browse":
				var face = ui.nearby.target
				if intent.role==game.relations.target and face.role==intent.role and not face.bot and is_same(face.source,game.nearby_ids.get(intent.role)):
					ui.people.other(face.source,game.visuals.get("portraits",{}),ui.hud.textures)
			else:
				infra.perform(op,intent)
		"title","sort_bag","swap_set","warehouse","pk_mode","attributes","profile","portrait","duel","rounds","prayer","standings","shop","welfare","guild","family","mail","friends","team","chat","second_password","message_reply","revive","challenge","specials","territories":
			infra.perform(op,intent)
		"open_world":
			await open_world_tab(intent.token)
		"share_location":
			var share:Dictionary = game.share_location(ui.chat.draft.text,ui.chat.draft.max_length)
			if share.has("warning"):
				ui.notice(share.warning)
			else:
				ui.chat.draft.text += share.token
				ui.chat.change(ui.chat.draft.text)
		"voice_begin":
			if not infra.start_voice():
				ui.chat.voice.unavailable()
		"voice_stop":
			finish_voice()
		"voice_preview":
			infra.recorder.preview()
		"voice_release":
			infra.recorder.release()
		"voice_send","voice_download":
			exchange_voice(intent)
		"token_remove":
			ui.tokens.remove_coupon(intent.id)
		"token_notice":
			ui.notice(intent.text)
		"voice_notice":
			ui.notice(intent.text)
		"chat_warning":
			ui.notice(intent.message)
		"chat_route":
			var move:Dictionary = game.navigate_link(intent.map,intent.position)
			quest_feedback(move)
			if move.has("warning"):
				ui.notice(move.warning)
			elif move.has("goal"):
				infra.perform("travel",move)
			elif move.has("path"):
				send_motion(move)
		"world_travel":
			if intent.has("activity"):
				var message:String = game.activity_warning(intent.activity)
				if message:
					ui.notice(message)
					return
			if intent.has("warning"):
				ui.notice(intent.warning)
				return
			if not intent.has("npc"):
				ui.local_map.dismiss()
			var destination:int = intent.destination
			var info:Dictionary = game.atlas_data().maps.get(str(destination),{})
			if not info.is_empty() and not intent.has("npc") and not intent.has("battle"):
				ui.notice("Dịch chuyển đến %s!"%info.Name)
			var action:Dictionary = game.navigate_contact(destination,intent.npc) if intent.has("npc") else game.navigate_map(destination)
			quest_feedback(action)
			if action.has("goal"):
				infra.perform("travel",action)
			elif action.has("path"):
				send_motion(action)
			elif action.has("warning"):
				ui.notice(action.warning)
		"navigate_here":
			var route:Dictionary = game.navigate_here(intent.map,intent.position,game.loot.selling)
			ui.local_map.info.text = route.get("warning","")
			if route.has("warning"):
				ui.notice(route.warning)
			elif route.has("path"):
				if not game.riding and game.mount_warning().is_empty():
					infra.perform("mount",{})
				send_motion(route)
				print("MAP_ROUTE ",intent.map)
		"access":
			if intent.action=="cancel":
				flow.access.clear()
				await infra.account_request("cancel",{})
				return
			var result:Dictionary = flow.access.step(intent.action,intent.fields)
			if result.has("submit"):
				ui.access.set_busy(true)
				ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").waiting(result.submit))
				result = flow.access.complete(await infra.account_request(result.submit,result.fields))
				ui.client_dialog.dismiss()
				ui.access.set_busy(false)
			ui.access.render(result)
			if result.has("dialog"):
				ui.client_dialog.present(result.dialog)
		"invalid":
			ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").message(flow.issue,flow.issue_title,{}))
		"login","server","back_login","select","leave","new_role","create","answer":
			ui.notice("")
			infra.perform(op,intent)

var balances := []
const Wallet = preload("res://src/game/wallet.gd")
var shells = preload("res://src/game/shells.gd").new()
var shell_count := 0
var drawing = preload("res://src/game/prize_draw.gd").new()
var prayer = preload("res://src/game/prayer.gd").new()
var prayer_data := {}

const BrowserObservation = preload("res://src/infra/browser_observation.gd")
var web_probe = BrowserObservation.new() if BrowserObservation.available() else null

func observe_browser():
	var ids := []
	if ui.form.login.is_visible_in_tree():
		ids.append("login")
	if ui.servers.is_visible_in_tree():
		ids.append("server-select")
	# The selection panel opens before its list arrives. Creation may
	# display the plain form when the optional skins are unavailable.
	if ui.form.frame.is_visible_in_tree():
		if ui.form.op=="select":
			ids.append("role-select")
		elif ui.form.op=="create":
			ids.append("role-create")
	if ui.startup.is_visible_in_tree():
		ids.append("resource-update" if ui.startup.downloading else "game-loading")
	if ui.cover.is_visible_in_tree():
		ids.append("map-loading")
	var popup:bool = ui.client_dialog.is_visible_in_tree() and not ui.client_dialog.current.get("welcome",false)
	if popup or ui.message_box.is_visible_in_tree():
		ids.append("dialog")
	# A spectator page reads the label it shows, e.g. "Đang xem: <tên bot>".
	if flow.spectating:
		web_probe.extra = {"spectator":ui.spectator.text if ui.spectator.visible else "",
			"spectatorNote":ui.spectator_note.text if ui.spectator_note.visible else "",
			"spectatorProgress":spectator_progress if infra.connection.phase=="entering" else "",
			"spectatorPanels":spectator_panels(),"spectatorTargets":spectator_targets()}
	web_probe.publish(str(name),ids,game.online,game.hero,infra.connection.phase,infra.connection.driver.character)

# Bảng đang mở và tâm các nút trên màn hình, để bài test Web bấm như người xem (#237).
func spectator_panels() -> Array:
	var open := []
	for pair in [["bag",ui.bag],["profile",ui.profile.panel],["skills",ui.skill_tree.panel],
			["allocation",ui.profile.allocation],["item",ui.item_details]]:
		if pair[1].is_visible_in_tree():
			open.append(pair[0])
	return open

func spectator_targets() -> Dictionary:
	var targets := {}
	var controls := {"toggle":ui.bottom.toggle,"bag":ui.bottom.bag,"profile":ui.profile.launch,"skills":ui.skill_tree.launch,
		"points":ui.profile.points}
	for slot in ui.profile.gear.equipment.size():
		if ui.profile.gear.slots.has(slot):
			controls["gear"] = ui.profile.gear.equipment[slot]
			break
	for key in controls:
		var control:Control = controls[key]
		if control.is_visible_in_tree():
			var point:Vector2 = control.get_viewport().get_screen_transform()*control.get_global_rect().get_center()
			targets[key] = [int(point.x),int(point.y)]
	return targets

func show_login_wait(stage:String):
	if stage==flow.login_wait:
		return
	flow.login_wait = stage
	if stage in ["directory","server"]:
		ui.form.login.hide()
	if stage in ["roster","role_list_sent"] and not ui.form.frame.visible:
		var art:Dictionary = infra.roster_art(false)
		ui.form.await_roster(art.get("skins",{}))
	ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").waiting(stage))

func show_scene_retry(phase:String,loading:Dictionary={}):
	var serial := infra.scene_prompt() if phase=="playing" else 0
	var dialog = ui.client_dialog
	if dialog.current.has("scene_retry") and dialog.current.scene_retry!=serial:
		dialog.dismiss()
	var retrying := phase=="loading_region" and loading.has("retry_title")
	if dialog.current.has("map_retry") and (not retrying or dialog.current.content!=loading.message):
		dialog.dismiss()
	if retrying and not dialog.visible:
		var warning := preload("res://src/flow/client_dialog.gd").message(loading.message,loading.retry_title)
		warning.map_retry = true
		dialog.present(warning)
	if serial and not dialog.visible:
		var notice := preload("res://src/flow/client_dialog.gd").message(
			"Không thể tải gói tài nguyên. Ấn OK để thử lại.","Không thể tải tài nguyên",
			{"op":"retry_scene_pack","serial":serial})
		notice.scene_retry = serial
		dialog.present(notice)

func _process(delta):
	if world_tab_open and not ui.local_map.world_map.visible:
		world_tab_open = false
		infra.release_world()
	if web_probe and web_probe.due(Time.get_ticks_msec(),ui.form.login.is_visible_in_tree()):
		observe_browser()
	step_prayer(delta)
	if ui.shells.panel.visible and shells.advance(delta):
		show_shells(false)
	var draw_ready := false
	if ui.draw_panel.visible and drawing.step(delta):
		ui.draw_panel.display(drawing.view())
		draw_ready = not ui.draw_panel.claim.disabled
	var view := get_viewport().get_visible_rect().size
	for i in ui.clicks.take():
		infra.play_click(game.display[1] if game.online else 100)
	for intent in ui.drain():
		handle(intent)
	if not started:
		if waiting:
			ui.layout(view)
			return
		var status:Dictionary = infra.get_update_status()
		if status.phase=="confirm":
			ui.startup.release()
			ui.layout(view)
			if not ui.client_dialog.visible:
				ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").update_resources())
				print("UPDATE_CONFIRM")
			return
		if ui.startup.finish_download(status):
			waiting = true
			ui.layout(view)
			await get_tree().create_timer(1.0).timeout
			waiting = false
			status = infra.get_update_status()
		if status.phase=="config":
			ui.startup.config_logo = ui.form.login_logo.texture
		ui.show_update_status(status)
		if status.phase!="ready":
			ui.layout(view)
			return
		var assets:Dictionary = infra.take_assets()
		var controls:Dictionary = infra.login_art()
		ui.client_dialog.frame.decorate(controls.get("role_intro_dialog.png"))
		ui.form.login_logo.texture = controls.get("role_intro_logo.png")
		waiting = true
		status.background = assets.textures.get("config_back")
		ui.startup.config_logo = ui.form.login_logo.texture
		ui.startup.textures = assets.textures
		ui.startup.display(status)
		ui.layout(view)
		print("CONFIG_READY ",status.version)
		await get_tree().create_timer(1.0).timeout
		ui.startup.release()
		assets.textures.erase("config_back")
		game.open(assets)
		ui.open(assets.textures.duplicate(),game.visuals.get("panels",{}))
		started = true
		if flow.spectating:
			infra.perform("watch",flow.spectator)
		infra.perf.finish("login_ui_ready")
		RenderingServer.frame_post_draw.connect(first_frame,CONNECT_ONE_SHOT)
		RenderingServer.frame_post_draw.connect(frame)
	var session:Dictionary = infra.session()
	if draw_ready and session.trace_visual:
		print("VISUAL draw claim ready")
	if previous=="playing" and session.phase!="playing":
		input_windows.clear()
		submission = preload("res://src/game/submission.gd").new()
	if (session.phase=="playing")!=(previous=="playing"):
		infra.voice_session(session.phase=="playing")
	if infra.recorder.recording and not infra.recorder.input:
		finish_voice()
	if session.phase not in ["playing","loading_region"] and previous in ["playing","loading_region"]:
		cancel_bonus()
	if session.phase=="playing":
		for award in session.bonus_updates:
			refresh_bonus(award)
		if bonus_progress and bonus_progress.get("total",0)>0:
			var downloaded:int = bonus_progress.get("done",0)+bonus_progress.get("waiting_bytes",0)
			if bonus_progress.has("request"):
				downloaded += bonus_progress.request.get_downloaded_bytes()
			downloaded += bonus_progress.get("verifying_bytes",0)
			var verifying:bool = bonus_progress.has("verifying_bytes") and downloaded==bonus_progress.total
			ui.resource_bonus.progress(bonus_progress.token,int(100.0*downloaded/bonus_progress.total),verifying)
	server_ms = session.now
	infra.background(delta,game.display[0],session.phase)
	game.pk_value = session.pk_value
	game.nearby_ids = session.nearby
	auto_options = session.auto_config
	auto_context = {"aura":session.aura_key if session.aura_key else "-1_0","learned":session.learned,"faction":session.faction,"route":session.route}
	auto_context.points = session.points
	auto_context.standing = session.standing
	auto_context.wealth = session.wealth
	auto_context.level = session.vitals.get("level",0)
	if ui.skill_tree.panel.visible and session.phase=="playing" and tree.needs_refresh(session.learned,session.route,session.points):
		refresh_tree(tree.selected)
	if session.phase=="playing" and session.shortcuts is String and game.shortcuts!=session.shortcuts:
		game.shortcuts = session.shortcuts
		game.refresh_shortcuts()
	if session.phase=="playing":
		if not session.prompt.is_empty():
			ui.present_prompt(session.prompt)
		if not session.tip.is_empty():
			ui.notice(session.tip)
	if not session.revival.is_empty() and session.phase=="playing":
		if not session.revival.has("close"):
			game.interrupt_activity()
		ui.revival.update_prompt(session.revival)
	if session.challenge!=null and session.phase=="playing":
		ui.challenge.present(session.challenge)
	if session.specials!=null:
		ui.local_map.replace_specials(session.specials)
	if session.welfare_reply:
		ui.query_progress.finish(session.welfare_reply)
	for code in session.territory_replies:
		ui.query_progress.finish(code)
	if session.owners!=null:
		ui.local_map.world_map.populate(session.owners)
	if previous=="servers" and session.phase=="servers" and not session.servers.is_empty() and not session.failure.is_empty() and session.failure!=ui.servers.last_error:
		ui.servers.last_error = session.failure
		ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").message(session.failure,session.failure_title if session.failure_title else "Lỗi",{}))
	if session.phase in ["loading_region","entering"]:
		if session.loading.has("region"):
			infra.queue_tiles(preload("res://src/game/world/map_layers.gd").entrance(session.loading.region,session.loading.spawn,view,game.display[2]))
		ui.cover.report(session.loading)
	if previous!=session.phase:
		previous = session.phase
		map_entry.cancel()
		flow.observe(session)
		if session.phase=="creation":
			session.options = game.village_options(session.villages)
		if session.phase in ["playing","lost"]:
			game.change_region(infra.take_region())
			if session.phase=="playing":
				infra.perf.mark("scene_config_loaded")
				ui.board.enter_map(game.map_id)
		ui.form.factions = game.visuals.get("factions",{})
		if session.phase in ["roster","creation"]:
			var intro:Dictionary = infra.roster_art()
			ui.form.skins = intro.get("skins",{})
			ui.cover.logo = ui.form.skins.get("logo")
			ui.form.picker.intros = intro.get("clips",[])
			ui.form.picker.sheets = intro.get("sheets",[])
		elif session.phase!="loading_villages":
			infra.release_roster()
			ui.form.skins = {}
		const Dialog = preload("res://src/flow/client_dialog.gd")
		if session.phase=="role_error":
			ui.client_dialog.present(Dialog.message(session.role_error,session.role_title,{"op":"role_back"}))
		else:
			if session.phase not in ["creating","entering"]:
				ui.show_session(session)
			if session.phase=="servers":
				ui.servers.last_error = session.failure
			if session.phase!="authenticating":
				ui.client_dialog.present(Dialog.session(session.phase,session.get("failure",""),session.get("failure_title","")))
		game.session(session)
		if session.phase=="playing":
			infra.perf.mark("presentation_begin")
			map_entry.begin(Time.get_ticks_msec())
			ui.cover.report({"name":game.region().get("Name",""),"actors":true})
			ui.cover.show()
			game.skill_buttons.aura_reset = false
			var restored:Dictionary = game.quick_aura(auto_context.aura)
			if restored:
				infra.perform("hotkey",{"aura":"%d_%d"%[restored.id,int(restored.active)]})
		ui.bottom.set_locked(game.lock_move)
	if session.phase=="authenticating":
		show_login_wait(session.get("login_wait","login"))
	show_scene_retry(session.phase,session.get("loading",{}))
	if flow.spectating:
		show_spectator(session.get("spectator",{}),session.phase)
	if session.phase in ["roster","creation","playing"] and not ui.cover.visible and not ui.client_dialog.visible:
		var warning:String = infra.take_version_warning()
		if warning:
			ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").message(warning,"Thông báo",{"op":"exit_game"}))
	var safe_margin := infra.margin(view.x)
	ui.layout(view,safe_margin)
	post.configure(game.display[14] if session.phase=="playing" else 0)
	post.world.visible = ui.in_scene
	if session.phase=="playing":
		if balances!=session.funds:
			balances = session.funds
			ui.wallet(Wallet.labels(balances))
			if ui.shop.visible:
				preload("res://src/game/shop.gd").update_funds(ui.shop.offers,session.funds)
				ui.shop.refresh()
		if session.rewards:
			for gain in Wallet.messages(session.rewards):
				ui.gains.enqueue(gain)
				if gain.has("chat"):
					ui.chat.append(gain.chat)
	for event in session.item_hints:
		if game.items.has(str(event.item)):
			var item:Dictionary = game.describe_item(event.row,event.amount)
			ui.rewards.push(item,game.icons.get("Icon/EquipIcon1.unity3d/hoicham",[]))
	if not session.bag_events.is_empty():
		var changes:Dictionary = game.refresh_bag(session.goods,session.bag_events)
		if session.phase=="playing" and changes.stop and not flow.spectating:
			send_motion(changes.stop)
		for text in changes.messages:
			ui.notice(text)
		if ui.bag.visible:
			ui.bag.before_update(session.bag_events)
			show_bag()
		if ui.trade.visible:
			ui.trade.set_inventory(preload("res://src/game/exchange.gd").inventory(game,item_context()),ui.hud.textures)
		if ui.stalls.visible:
			var updated_stock:Array = preload("res://src/game/shop.gd").stock(session.goods,game.items,false)
			ui.stalls.set_inventory(preload("res://src/game/stall_items.gd").decorate(updated_stock,game.items,game.icons,game.rating))
		if ui.submission.visible and not ui.submission.code.visible:
			submission.sync(session.goods)
			render_submission()
	if session.phase=="playing" and (session.warehouse.open or ui.warehouse.visible):
		ui.warehouse.display(preload("res://src/game/warehouse.gd").screen(game,session,item_context()),ui.hud.textures,ui.chat.last_private)
	if not session.dialog.is_empty():
		ui.show_dialog(game.describe_dialog(session.dialog))
	if not session.portal_error.is_empty():
		ui.notice(session.portal_error)
	if session.phase=="playing" and map_entry.started<0 and not flow.spectating:
		var gate:Dictionary = game.portal(delta,session.vitals.get("level",0))
		if gate.has("warning"):
			ui.notice(gate.warning)
		elif not gate.is_empty():
			infra.perform("portal",gate)
	game.alive = session.get("vitals",{}).get("values",[0])[0]>0
	game.render_rate = session.rate
	game.steer(session.vitals,session.steering,session)
	if session.phase=="playing":
		game.begin_actor_frame(delta)
	if not flow.spectating and session.phase=="playing" and game.display_queue.due(game.local_actor) and map_entry.started<0 and session.revival.is_empty() and session.vitals.has("values"):
		if ui.revival.sync_health(game.alive,game.tables.maps,game.map_id,game.hero):
			game.interrupt_activity()
	game.loot.selling = session.get("has_stall",false)
	game.stalls(session.nearby,session.get("own_stall",""))
	var picked_stall:int = ui.stall_labels.take()
	if picked_stall and session.phase=="playing" and not game.frozen and not flow.spectating:
		process_vendor(game.visit_vendor(picked_stall))
	if session.phase=="playing":
		refresh_nearby(session,delta)
	else:
		game.relations.target = 0
		game.relations.slots.clear()
	var talk:int = ui.npc_talk.take()
	if talk:
		contact_pick.cancel()
	var contact:Dictionary = {} if flow.spectating else contact_pick.step(game,session,Time.get_ticks_msec())
	if contact.has("npc") or (contact.has("path") and not contact_pick.pending.get("gather",true)):
		monster_pick.stop()
		game.relations.target = 0
		ui.nearby.target.clear()
	if contact.has("path"):
		send_motion(contact)
	elif contact.has("collect"):
		infra.perform("collect",contact)
	elif contact.has("npc"):
		infra.perform("talk",contact)
	elif contact.has("warning"):
		ui.notice(contact.warning)
	var progress:Dictionary = game.gathering.update(session.progress,delta) if session.phase=="playing" else {}
	for effect in session.levels:
		game.magic.decorate(session.local_id,effect,session.rate)
	for message in game.quest_updates(session.tasks,session.local_id,session.rate):
		ui.notice(message)
	if session.tasks and ui.book.panel.visible:
		ui.book.refresh_status(game.tasks.completed)
		if ui.book.selected:
			ui.book.show_detail(game.book_detail(ui.book.selected.id))
	if session.phase=="playing":
		var reply:Dictionary = game.receive_casts(session)
		if reply.has("warning") and not flow.spectating:
			ui.notice(reply.warning)
	# A spectator draws the bot and its world. Automation stays with the bot.
	if session.phase=="playing" and flow.spectating:
		game.creature_step(session,delta)
	elif session.phase=="playing":
		var combat_now := Time.get_ticks_msec()
		var assist:Dictionary = game.camp_support(session,combat_now)
		if assist.has("notice"):
			ui.notice(assist.notice)
		if assist.has("wine"):
			infra.perform("use_items",{"ids":[assist.wine]})
		var support:Dictionary = game.prepare_support(session,combat_now)
		if support.has("skill"):
			infra.perform("cast",support)
		elif support.has("warning"):
			ui.notice(support.warning)
		for id in assist.invite:
			infra.perform("team",{"action":"invite","other":id})
		var auto:Dictionary = game.quest_action(session,combat_now)
		quest_feedback(auto)
		if game.merchant.announce(Time.get_ticks_msec()):
			ui.notice("Đang thực hiện bán đồ")
		if auto.has("sell"):
			infra.perform("sell",auto)
		if auto.get("sort",false):
			infra.perform("sort_bag",{"automatic":true})
		if auto.has("notice"):
			ui.notice(auto.notice)
		if auto.has("dismount"):
			infra.perform("mount",{})
		elif auto.has("path"):
			send_motion(auto)
		elif auto.has("take"):
			infra.perform("take",auto)
		elif auto.has("collect"):
			infra.perform("collect",auto)
		elif auto.has("goal"):
			infra.perform("travel",auto)
		elif auto.has("warning"):
			ui.notice(auto.warning)
		game.creature_step(session,delta)
		if not ui.bottom.showing_skills() or game.frozen:
			game.skill_buttons.fingers.clear()
		for action in game.skill_buttons.advance(delta):
			handle_skill_button(action)
		monster_pick.tick(game,session.monsters,delta)
		var cast_event:Dictionary = {} if support or auto else game.attack_step(session)
		for announcement in game.aid.drain():
			ui.notice(announcement)
		if cast_event.has("dismount"):
			infra.perform("mount",{})
		elif cast_event.has("warning"):
			ui.notice(cast_event.warning)
		elif cast_event.has("path"):
			send_motion(cast_event)
		elif cast_event.has("skill"):
			infra.perform("cast",cast_event)
	if session.phase=="playing":
		ui.top_functions.apply(session.icon_states)
		ui.people.affiliation = session.affiliation
		ui.people.factions = game.visuals.get("factions",{})
	else:
		ui.people.contacts = []
		ui.people.team_id = -1
		ui.people.leader = -1
	if not session.team.is_empty():
		ui.people.leader = session.team.leader
		ui.people.team_id = session.team.id
		var cards := {}
		if ui.team.panel.visible or session.team.get("show_team",false):
			cards = preload("res://src/game/team_cards.gd").build(session.team.members,session,game.visuals,game.items,
				ui.profile.gear.reserve.button_pressed,int(game.female))
		ui.team.receive(session.team,game.visuals.factions,game.visuals.portraits,ui.hud.textures,game.tables.get("maps",{}),cards)
		if not session.team.tip.is_empty():
			ui.notice(session.team.tip)
	if session.trade:
		ui.trade.display(preload("res://src/game/exchange.gd").screen(game,session,item_context()),ui.hud.textures)
	elif ui.trade.visible:
		ui.trade.available = session.money
	if session.stall:
		ui.stalls.display(preload("res://src/game/shop.gd").stall(session.stall,session.goods,game.items,game.icons,game.rating),ui.hud.textures,game.capacity)
	if ui.auto_panel.panel.visible and session.bag_events and session.phase=="playing":
		ui.auto_panel.choices = game.auto_choices(auto_context.learned,auto_context.faction,auto_context.route,ui.auto_panel.draft)
		ui.auto_panel.refresh()
	if session.tokens and not ui.tokens.panel.visible:
		ui.tokens.open(preload("res://src/game/shop.gd").catalog(session.tokens,game.items,session.funds,session.goods,game.icons),ui.hud.textures)
	elif ui.tokens.panel.visible:
		const TokenShop = preload("res://src/game/shop.gd")
		if ui.tokens.catalog.funds!=session.funds:
			TokenShop.balance(ui.tokens.catalog,session.funds)
			ui.tokens.refresh()
		if session.bag_events:
			TokenShop.replace_coupons(ui.tokens.catalog,session.goods,game.items,game.icons)
	if session.shop or (ui.shop.visible and session.bag_events):
		ui.shop.set_inventory(preload("res://src/game/shop.gd").counter(game,session,item_context()),ui.hud.textures)
	if session.shop:
		ui.shop.display(preload("res://src/game/shop.gd").view(session.shop,game.items,session.funds))
	if session.welfare:
		var was_rolling:bool = ui.welfare.rolling
		ui.welfare.receive(session.welfare,game.items,game.icons,ui.hud.textures)
		if session.trace_visual and was_rolling and not ui.welfare.rolling:
			print("VISUAL welfare ready ",session.welfare.kind)
	if session.guild:
		var guild:Dictionary = session.guild
		if guild.has("donated"):
			guild.amount = game.tasks.money(guild.donated)
		if guild.has("info"):
			for key in [7,9,10]:
				guild[key] = game.tasks.money(guild.info[key])
		ui.guild.receive(guild,game.visuals.factions)
	if session.family:
		ui.family.receive(session.family,game.visuals.factions,ui.hud.textures.get("family"))
	if session.mail:
		ui.mail.receive(game.letter(session.mail,item_context()))
	if session.friends:
		ui.people.contacts = session.friends.contacts
		ui.friends.receive(session.friends,game.visuals.factions,game.visuals.get("portraits",{}),ui.hud.textures)
	for update in session.people:
		if update[0]==50055:
			ui.team.mini.portrait(update[1],update[2],game.visuals.get("portraits",{}),ui.hud.textures)
			ui.friends.portrait(update[1],update[2])
			ui.nearby.portrait(update[1],game.visuals.get("portraits",{}).get(str(update[2]),{}),ui.hud.textures)
			ui.people.avatar(update[1],game.visuals.get("portraits",{}).get(str(update[2]),{}),ui.hud.textures)
			ui.inspection.portrait(update[1],update[2],game.visuals,ui.hud.textures)
		elif update[0] in [111,50099]:
			var card:Dictionary = preload("res://src/game/inspection.gd").build(update[0],update[1],game.visuals,game.elements,game.items)
			if not card:
				continue
			for pos in card.gear:
				var item:Dictionary = card.gear[pos]
				if game.items.has(str(item[2])):
					card.slots[pos] = game.describe_item(item,item[9])
			preload("res://src/game/inspection.gd").prepare(card,game.items,item_context())
			ui.inspection.display(card,ui.hud.textures)
		else:
			ui.people.factions = game.visuals.get("factions",{})
			ui.people.names = game.atlas_data().maps
			ui.people.receive(update[0],update[1],game.visuals.get("portraits",{}),ui.hud.textures)
			if update[0]==50076 and not ui.people.loading.visible:
				ui.query_progress.finish(50076)
	for notice in session.boards:
		if notice[0]==50072:
			receive_shells(notice[1],session.goods)
			continue
		if notice[0]==50095:
			var round_data:Dictionary = notice[1]
			var gear := {}
			for pair in round_data.get("rows",[round_data.row] if round_data.has("row") else []):
				var id := int(pair[0])
				var item:Dictionary = game.items.get(str(id),{})
				if not gear.has(id) and item.get("IsEquip",false):
					var score:Dictionary = game.rating.calculate(item,0,{})
					gear[id] = {"tier":clampi((int(score.get("StarLevel",0))-11)/2,0,4),
						"blocked":not preload("res://src/game/bag_items.gd").eligible(item,item_context())}
			ui.rounds.display(round_data,game.items,game.icons,ui.hud.textures,gear,game.visuals.get("round_guide",""))
			continue
		if notice[0]==50154:
			var opening:bool = notice[1][3][0]==0
			if opening or ui.draw_panel.visible:
				if drawing.receive(notice[1],game.items,randi_range(3,5)):
					if opening:
						var draw_cells := {"slots":{}}
						for card in drawing.rows:
							if card.source:
								card.merge(game.describe_item(card.source,1),true)
								draw_cells.slots[draw_cells.slots.size()] = card
						preload("res://src/game/bag_items.gd").decorate(draw_cells,game.items,item_context())
					ui.draw_panel.display(drawing.view(),opening,ui.hud.textures)
				else:
					ui.notice("Thông tin vòng quay bị lỗi!")
			continue
		if notice[0]==50135:
			receive_prayer(notice[1])
			continue
		ui.board.chart.factions = game.visuals.factions
		if notice[0]==50063:
			ui.nearby.panel.hide()
		var board_notice:String = ui.board.accept(notice[0],notice[1])
		if board_notice:
			ui.notice(board_notice)
	for chat in session.chat:
		if chat[4]==1 and chat[3] is String:
			ui.notifications.broadcast(chat[3])
		ui.chat.append(chat)
	if session.phase=="playing":
		process_windows(session)
	elif level_up.opened or enhance.opened or signet.opened:
		level_up.clear()
		ui.level_up.hide()
		ui.level_up.drain()
		enhance.clear()
		ui.enhance.hide()
		ui.enhance.drain()
		signet.clear()
		ui.signet.hide()
		ui.signet.drain()
	if session.phase=="playing":
		game.title = session.name
		for id in session.nearby:
			if game.players.has(id):
				game.players[id].title = session.nearby[id].get(2,game.players[id].title)
	if ui.crafting.panel.visible and session.phase=="playing":
		# A begin reply resets the progress bar for one frame.
		crafting.advance(delta)
		crafting.observe(session)
		if crafting.automatic and crafting.ready and not flow.spectating:
			send_recipe()
		ui.crafting.update_status(crafting.status())
	if session.phase=="playing":
		for row in session.profiles:
			if row.get(2,false) and not ui.profile.panel.visible:
				ui.profile.populate(game.visuals.portraits,ui.hud.textures,int(game.female))
			ui.profile.receive(row)
		ui.profile.update_face(session.role,session.vitals.get("portrait",0),game.visuals.portraits,ui.hud.textures)
		ui.profile.update_mode(session.relation[10],session.pk_value,ui.hud.textures,game.pad_margin)
		if ui.profile.panel.visible:
			const Gear = preload("res://src/game/profile_gear.gd")
			var state := Gear.snapshot(session,ui.profile.gear.reserve.button_pressed)
			if ui.profile.gear.state!=state:
				var own := Gear.build(state,game.visuals,game.elements,game.items,int(game.female))
				for pos in own.gear:
					var equipped:Dictionary = own.gear[pos]
					if game.items.has(str(equipped[2])):
						own.slots[pos] = game.describe_item(equipped,equipped[9])
				Gear.prepare(own,game.items,item_context())
				ui.profile.gear.display_own(own,ui.hud.textures,state)
			ui.profile.update_resources(session.vitals,session.energy,game.symbols)
			ui.profile.titles.update_list(session.honors,session.chosen,game.tables.titles)
			if ui.profile.standing.visible:
				ui.profile.standing.refresh(game.tables.get("reputation",[]),session.standing,session.prestige,session.honor,session.wealth)
	game.speed = session.speed
	if session.phase=="playing" and game.ground.pending and not flow.spectating:
		var move:Dictionary = game.check_ground(Time.get_ticks_msec(),session.has_stall)
		if move.has("path"):
			contact_pick.cancel()
			npc_shortcut.approaching = 0
			monster_pick.stop()
			ui.nearby.target.clear()
			send_motion(move)
		elif move.has("warning"):
			ui.notice(move.warning)
	if not flow.spectating and (session.phase=="loading_region" or (session.phase=="playing" and map_entry.started<0)):
		var action:Dictionary = game.progress(session.rejection)
		quest_feedback(action)
		if action.has("goal"):
			infra.perform("travel",action)
		elif action.has("path"):
			send_motion(action)
		elif action.has("warning"):
			ui.notice(action.warning)
	ui.sync_admin(session)
	if session.phase=="playing" and game.riding!=session.riding:
		ui.set_riding(session.riding)
		game.riding = session.riding
		game.update_suit()
	if session.phase=="playing":
		game.loot.selling = session.has_stall
		var refusal:String = game.joystick_notice()
		if refusal:
			ui.notice(refusal)
	var ids:Array = game.advance(delta,infra.stats(),safe_margin)
	if infra.perf.waiting_for_move and session.phase=="playing":
		infra.perf.movement(game.hero)
	if session.phase=="playing" and not flow.spectating:
		infra.perform("location",{"point":game.hero})
		var quick:Dictionary = quick_items.tick(session,game.items,game.icons,game.alive and game.conditions.action_allowed(),ui.quick_items.drain())
		ui.quick_items.display(quick,ui.hud.textures)
		if quick.has("use"):
			infra.perform("use_items",{"ids":[quick.use]})
		if quick.has("save"):
			infra.perform("save_auto",{"values":quick.save})
		if quick.has("warning"):
			ui.notice(quick.warning)
		var supplies:Dictionary = game.supplies.tick(Time.get_ticks_msec(),session,game.items)
		for dbids in supplies.get("uses",[]):
			infra.perform("use_items",{"ids":dbids})
		for notice in supplies.get("messages",[]):
			ui.notice(notice)
	elif session.phase in ["roster","disconnected"]:
		quick_items.clear()
	ui.network_info(session.ping if session.phase=="playing" else -1,session.responses,session.rate,session.charge)
	if session.phase=="playing" and not flow.spectating:
		var vendor:int = game.reached_vendor()
		if vendor:
			infra.perform("stall",{"action":7,"id":vendor})
	ui.monster_face.display(game.casting.selected,session.get("monsters",{}),game.elements,ui.hud.textures,Time.get_ticks_msec(),
		session.phase=="playing" and not game.frozen and not game.relations.target,ui.nearby.launch.visible and not ui.nearby.target.visible)
	var movement:Dictionary = game.take_movement()
	if not movement.is_empty():
		send_motion(movement)
	var job:Dictionary = game.magic.take()
	if job:
		load_magic(job)
	for preview in ui.role_previews:
		if preview.waiting_for_pose and preview.is_visible_in_tree():
			var preview_key:String = game.wardrobe.select(preview.skin,preview.male,0,"NormalStand")
			if preview_key:
				var poses:Array = game.wardrobe.cache[preview_key]
				preview.animate(poses,preload("res://src/game/inspection.gd").preview(poses,preview.glow))
	var clothing:Dictionary = game.wardrobe.take()
	if clothing:
		load_equipment(clothing)
	var request:Dictionary = game.actor_request(session.population)
	if not request.is_empty():
		load_actor(request)
	game.loot.selling = session.has_stall
	var shortcut:Dictionary = {} if flow.spectating else npc_shortcut.step(game,Time.get_ticks_msec(),talk,session.phase=="playing",session.has_stall)
	ui.npc_talk.display(npc_shortcut.target,ui.nearby.launch.visible and ui.nearby.visible and not ui.dialogue.visible and not ui.bag.visible and not ui.local_map.visible)
	if shortcut.has("path") or shortcut.has("npc"):
		monster_pick.stop()
		game.relations.target = 0
		ui.nearby.target.clear()
	if shortcut.has("path"):
		send_motion(shortcut)
	elif shortcut.has("npc"):
		infra.perform("talk",shortcut)
	elif shortcut.has("warning"):
		ui.notice(shortcut.warning)
	var arrived:Dictionary = {} if flow.spectating else game.arrival(Time.get_ticks_msec(),session.get("has_stall",false))
	if not arrived.is_empty():
		if arrived.has("path"):
			send_motion(arrived)
		elif arrived.has("warning"):
			ui.notice(arrived.warning)
		if arrived.has("npc"):
			infra.perform("talk",arrived)
	if ui.local_map.visible:
		ui.local_map.sync_motion(game.motion.path,session.get("members",{}),ui.team.me)
		if game.state.has("map_point") and ui.local_map.hero!=game.state.map_point:
			ui.local_map.follow(game.map_id,game.state.map_point,game.online and game.region().get("ShowMiniMap",false))
	var state:Dictionary = game.render(infra.world_tiles(game.map_id,ids,session.phase,game.terrain.layers.slots,game.state.get("margin_tiles",[])))
	ui.headers.update_rows(state,game.sprites.onscreen,game.sprites.crowd.clips,session.get("monsters",{}),
		session.get("residents",{}),game.elements,ui.hud.textures,game.sprites.crowd.generation,Time.get_ticks_msec(),session.get("zones",{}))
	state.skill_sounds = game.magic.sounds
	state.voices = game.sprites.crowd.sounds(game.sprites.onscreen,state.elapsed)
	infra.audio(state,game.frozen)
	state.progress = progress
	state.bar = game.quick_slots(session.learned,session.now) if session.phase=="playing" else []
	state.aura = game.quick_aura(auto_context.aura) if session.phase=="playing" else {}
	state.directional = game.skill_buttons.directional
	state.skill_mode = game.combat_indicator()
	state.effects = game.update_effects(session.effect_events,session.now) if session.phase=="playing" else []
	state.vitals = session.get("vitals",{})
	if state.vitals:
		state.portrait = ui.profile.avatar.sprite
		state.element_icon = ui.hud.meters.element_icon(session.get("faction",0),game.visuals.factions,game.elements)
	var headers:Array = preload("res://src/game/role_headers.gd").project(state,session,game.tables.get("titles",{}),
		game.tables.get("rules",{}).get(str(game.map_id),{}).get("AllowPK",false),game.tables.get("offices",[]),game.tables.get("mantles",[]))
	ui.role_headers.update_rows(headers,ui.hud.textures,game.sprites.crowd.generation,Time.get_ticks_msec())
	ui.stall_labels.update_rows(ui.role_headers.admitted,game.vendors,game.own_stall,state.zoom,game.sprites.crowd.generation,Time.get_ticks_msec(),ui.hud.textures.get("top_functions"))
	var radar_data := preload("res://src/game/radar.gd").project(state,session,game.sprites.crowd.portals.active,
		game.tables.get("maps",{}).get(str(game.map_id),{}).get("ShowMiniMap",false),
		game.tables.get("rules",{}).get(str(game.map_id),{}).get("AllowPK",false),game.creatures)
	ui.radar.refresh(radar_data,game.terrain.tiles,game.terrain.positions,ui.hud.textures,game.sprites.crowd.generation,Time.get_ticks_msec())
	state.radar_shift = ui.radar.shift
	state.radar_debug = radar_data.get("world_position","")
	ui.local_map.sync_quests(session.get("npc_states"),ui.hud.textures)
	state.tasks = game.tracked if session.phase=="playing" else []
	var playing_field:bool = session.phase=="playing"
	ui.caption.display(view,ui.hud.textures.get("decoration"),playing_field and game.finding_path(),playing_field and game.combat_indicator()!=0)
	ui.draw_state(state)
	if playing_field and map_entry.started>=0:
		var now := Time.get_ticks_msec()
		var elapsed := now-map_entry.started
		if game.entry_ready(map_entry,now,session.monsters,session.pending_monsters):
			ui.cover.hide()
			infra.perf.reveal(game.hero)
			print("MAP_PRESENTED map=",game.map_id," wait_ms=",elapsed)
		elif infra.perf.active:
			infra.perf.blocked_by(map_entry.blocker)

var spectator_notice := ""
var spectator_progress := ""

# Chế độ khán giả (#237): Túi đồ, Nhân vật, Kỹ năng mở tại chỗ từ dữ liệu bot đã nhận,
# không gửi gì lên. Chi tiết món không có nút thao tác; cây kỹ năng không cộng điểm.
var spectator_attributes := {}

func spectator_panel(op:String,intent:Dictionary) -> bool:
	match op:
		"profile":
			if infra.connection.phase!="playing":
				return true
			ui.profile.populate(game.visuals.portraits,ui.hud.textures,int(game.female))
			if spectator_attributes:
				ui.profile.receive({1:spectator_attributes,2:true})
			else:
				ui.profile.panel.show()
			return true
		"tree":
			return intent.get("action") not in ["open","tab","close","info"]
		"inspect_item":
			intent.actions = []
			intent.erase("shop")
	return false

func show_spectator(data:Dictionary,phase:String):
	spectator_attributes = data.get("attributes",{})
	ui.show_spectator(data)
	# A long snapshot is applied before the scene is built. Show its progress.
	var loading:Dictionary = data.get("loading",{})
	if phase=="entering" and loading and data.get("ended","").is_empty():
		var text:String = preload("res://src/flow/spectator_progress.gd").text(loading)
		if text!=spectator_progress:
			spectator_progress = text
			ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").message(text))
	var ended:String = data.get("ended","")
	if ended and ended!=spectator_notice:
		spectator_notice = ended
		var detail:String = data.get("detail","")
		ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").message(ended+("\n\n"+detail if detail else ""),"Kết thúc xem",{}))

func first_frame():
	infra.report_frame()

func frame():
	infra.sample()

func snapshot() -> Dictionary:
	return game.snapshot()

func load_equipment(request:Dictionary):
	var data:Dictionary = await infra.layers(request)
	game.wardrobe.complete(request,data)

func load_actor(request:Dictionary):
	var clip:Dictionary = await infra.actor_clip(request.resource,request.direction,request.motion)
	game.actor_ready(request,clip)

func open_world_tab(token:int):
	var pack:Dictionary = await infra.world_pack()
	if token!=ui.local_map.revision or not ui.local_map.visible:
		return
	var art:Dictionary = infra.world_art(pack)
	ui.local_map.show_world(token,game.atlas_data(),art)
	world_tab_open = ui.local_map.world_map.visible

func open_local_map():
	var data:Dictionary = game.local_map()
	if data.has("warning"):
		ui.notice(data.warning)
		return
	if data.is_empty():
		return
	game.pause()
	var token:int = ui.local_map.present(data)
	var image:Texture2D = await infra.preview(data.id)
	ui.local_map.receive(token,image)

func send_recipe():
	var order:Dictionary = crafting.request()
	if order.has("warning"):
		ui.notice(order.warning)
	elif order:
		order.profession = int(crafting.recipe.get("Belong",0))
		infra.perform("craft",order)

func craft_cards(rows:Array):
	if not rows:
		return
	var cells := {"slots":{}}
	for card in rows:
		cells.slots[cells.slots.size()] = card
		card.merge(game.describe_item(card.source,card.count),true)
		card.name = game.rating.label(game.items[str(card.id)],0,false)
	preload("res://src/game/bag_items.gd").decorate(cells,game.items,item_context())

func produce(intent:Dictionary):
	if not game.online or (intent.action!="open" and not ui.crafting.panel.visible):
		return
	var depth := -1
	match intent.action:
		"open":
			if ui.crafting.panel.visible:
				return
			crafting = preload("res://src/game/crafting.gd").new()
			crafting.data = game.tables.trades
			crafting.items = game.items
			ui.crafting.panel.show()
			depth = 0
		"close":
			if not crafting.pending:
				ui.crafting.panel.hide()
		"tab":
			crafting.reset(intent.id)
			depth = 0
		"category":
			crafting.choose(intent.id)
			depth = 1
		"kind":
			crafting.choose(crafting.category,intent.id)
			depth = 2
		"level":
			crafting.choose(crafting.category,crafting.kind,intent.id)
			depth = 3
		"select":
			crafting.select(intent.id)
			var components:Dictionary = crafting.components()
			craft_cards(components.products)
			craft_cards(components.materials)
			ui.crafting.display_components(components,ui.hud.textures)
		"once":
			send_recipe()
		"all":
			crafting.automatic = true
		"stop":
			crafting.automatic = false
	if depth>=0:
		var choices:Dictionary = crafting.choices()
		craft_cards(choices.cards)
		ui.crafting.refresh(choices,depth,ui.hud.textures)

func forge_bag(result:Dictionary) -> Dictionary:
	if not result.has("view"):
		return {}
	return preload("res://src/game/bag_items.gd").decorate(game.bag(),game.items,item_context())

func process_windows(session:Dictionary):
	var enhancing:bool = enhance.opened
	var upgrade:Dictionary = level_up.tick(session,game.items,game.upgrades,ui.level_up.drain())
	ui.level_up.display(upgrade,game.icons,ui.hud.textures,forge_bag(upgrade))
	if upgrade.get("dismiss_item",false):
		ui.item_details.hide()
	if upgrade.has("warning"):
		ui.notice(upgrade.warning)
	if upgrade.has("order"):
		infra.perform("forge",upgrade.order)
	var gear:Dictionary = enhance.tick(session,game.items,game.upgrades,ui.enhance.drain())
	ui.enhance.display(gear,game.icons,ui.hud.textures,forge_bag(gear))
	if gear.get("dismiss_item",false):
		ui.item_details.hide()
	if gear.has("warning"):
		ui.notice(gear.warning)
	if gear.has("order"):
		infra.perform("forge",gear.order)
	var seal:Dictionary = signet.tick(session,game.items,game.upgrades.levels,ui.signet.drain())
	ui.signet.display(seal,game.icons,ui.hud.textures,forge_bag(seal))
	if seal.get("dismiss_item",false):
		ui.item_details.hide()
	if seal.has("warning"):
		ui.notice(seal.warning)
	if seal.has("order"):
		infra.perform("forge",seal.order)
	if not session.windows.is_empty() or (not ui.submission.visible and not input_windows.stack.is_empty()):
		receive_inputs(session.windows,session.goods)
	for window in session.windows:
		if window.name=="UIEnhance":
			enhancing = window.open
		if crystals.accepts_window(window,ui.crystals.visible,enhancing):
			if window.open:
				crystals = preload("res://src/game/crystals.gd").new()
				if not crystals.configure(window.name,window.args,game.items,game.upgrades.values):
					continue
				crystals.sync(session)
				show_crystals(true)
			else:
				ui.crystals.hide()
	if not ui.crystals.visible:
		return
	crystals.money = session.money
	crystals.locked = session.locked
	for result in session.forge_results:
		if result.command==crystals.command():
			crystals.sync(session)
			crystals.complete()
			show_crystals()
	if session.bag_events:
		crystals.sync(session)
		show_crystals()

func show_crystals(opening:=false):
	var bag:Dictionary = preload("res://src/game/bag_items.gd").decorate(game.bag(),game.items,item_context())
	ui.crystals.display(crystals.view(game.items,bag,game.icons),ui.hud.textures,opening)

func change_stones(intent:Dictionary):
	if not game.online or not ui.crystals.visible:
		return
	if not crystals.current(intent,game.local_actor,game.inventory.entries):
		return
	match intent.action:
		"combine":
			var request:Dictionary = crystals.order(crystals.money,crystals.locked)
			if request.has("warning"):
				ui.notice(request.warning)
			else:
				infra.perform("forge",request)
			return
		"add":
			if crystals.stock.has(intent.id):
				var warning:String = crystals.add(crystals.stock[intent.id])
				if warning:
					ui.notice(warning)
		"remove":
			crystals.remove(intent.id)
		"payment":
			crystals.bound = intent.bound
	show_crystals()

func receive_inputs(windows:Array,goods):
	var form = ui.submission
	var active:Dictionary = input_windows.update(windows,goods,game.items,form.visible,form.code.text,form.bag.scroll_horizontal)
	if active.is_empty():
		return
	submission = active.model
	var gift:bool = active.command==input_windows.GIFT
	render_submission(true,gift)
	if gift:
		form.code.text = active.code
	else:
		form.bag.scroll_horizontal = active.scroll

func render_submission(fresh:=false,gift:=false):
	if ui.submission.preview:
		ui.item_details.hide()
		ui.submission.preview = false
	ui.submission.display({} if gift else submission.view(game.icons,game.capacity),fresh)

func submit_items(intent:Dictionary):
	if not game.online or not ui.submission.visible:
		return
	match intent.action:
		"put":
			var warning:String = submission.put(intent.id)
			if warning:
				if ui.submission.preview:
					ui.item_details.show()
				ui.notice(warning)
				return
		"remove":
			submission.remove(intent.id)
		"send":
			var order:Dictionary
			if intent.gift:
				if intent.value.is_empty():
					ui.notice("Hãy nhập GiftCode!")
					return
				order = {"command":252,"code":intent.value}
			else:
				order = submission.submit()
				if order.has("warning"):
					ui.notice(order.warning)
					return
			infra.perform("submission",order)
			ui.submission.hide()
			return
	render_submission()

func receive_prayer(state:Dictionary):
	if state.action!=0 and not ui.prayer.panel.visible:
		return
	prayer_data = state
	prayer.apply(state,randi_range(20,51))
	if prayer.rolling:
		ui.prayer.lock()
	else:
		show_prayer()

func step_prayer(delta:float):
	if not prayer.rolling:
		return
	if not ui.prayer.panel.visible:
		prayer.rolling = false
		return
	prayer.step(delta)
	if prayer.rolling:
		ui.prayer.point(prayer.angle(),prayer.selected)
	else:
		show_prayer()

func show_prayer():
	var details:Dictionary = prayer.describe(prayer_data,game.visuals.prayers,game.spells.data.skills,game.items,game.icons)
	ui.prayer.display(prayer_data,details,ui.hud.textures)
	ui.prayer.point(prayer.angle(),prayer.selected)

func receive_shells(data:Dictionary,goods):
	var opened:bool = ui.shells.panel.visible
	if data.kind!=0 and not opened:
		return
	shells.receive(data,game.items,opened)
	shell_count = 0
	if goods:
		for good in goods:
			if good[2]==746:
				shell_count += good[9]
	show_shells(data.kind==0 and not opened)

func show_shells(opening:bool):
	ui.shells.display({"enabled":shells.enabled,"stage":shells.stage,"pos":shells.pos,
		"storage":shells.storage,"owned":shell_count,"bet":shells.bet,"history":shells.history,
		"turning":shells.left>0,"rates":game.visuals.circle.BetRates,"stages":shells.stages(game.visuals.circle,game.items),
		"revision":shells.stage_version,"reward":shells.reward(game.visuals.circle,game.items)},opening,ui.hud.textures)

func load_magic(job:Dictionary):
	var clip:Dictionary = await infra.spell_clip(job)
	game.magic.complete(job,clip)

var tree = preload("res://src/game/skill_tree.gd").new()

func refresh_tree(index:int):
	var weapon:Dictionary = game.inventory.first(3)
	var category:int = game.items.get(str(weapon.get(2,-1)),{}).get("Category",-1)
	var basic:int = preload("res://src/game/quickbar.gd").basic(game.spells.data.skills,category)
	tree.load_rows(game.visuals.factions.get(str(auto_context.faction),{}),auto_context.route,auto_context.level,
		auto_context.points,auto_context.learned,game.spells.data.skills,basic)
	tree.choose(index)
	ui.skill_tree.configure(ui.hud.textures,game.effect_tables.icons)
	ui.skill_tree.display(tree.view(),-1,true)

func change_tree(intent:Dictionary):
	var menu = ui.skill_tree
	if intent.action in ["tab","close"] and tree.added and not intent.get("confirmed"):
		menu.ask(intent,tree.selected)
		return
	match intent.action:
		"open":
			refresh_tree(tree.selected if menu.panel.visible else 0)
		"tab":
			tree.choose(intent.index)
			menu.display(tree.view())
		"close":
			tree.choose(0)
			menu.panel.hide()
		"keys":
			ui.hotkeys.open(game.bindings(auto_context))
			ui.hotkeys.move_to_front()
		"info":
			var tip:Dictionary = tree.details(intent.index,game.spells,game.symbols,game.visuals.factions,auto_context.faction)
			if tip:
				tip.main.fallback_icon = game.icons.get("Icon/EquipIcon1.unity3d/hoicham",[])
			ui.item_details.display(tip,game.effect_tables.icons,ui.hud.textures)
		"more","less":
			tree.adjust(intent.index,1 if intent.action=="more" else -1)
			menu.display(tree.view(),intent.index)
		"save":
			if tree.added and tree.route==0 and not intent.get("confirmed"):
				menu.ask(intent,tree.selected,tree.groups[tree.selected].name)
			elif tree.added:
				infra.perform("distribute",tree.order())

func focus_role(id:int):
	game.ground.mark_target(Time.get_ticks_msec())
	game.sprite_index.marked = id
	game.casting.selected = id if game.players.has(id) else -1
	if game.players.has(id):
		game.auto_target.remember(Time.get_ticks_msec(),id,game.players[id].hp)
	monster_pick.stop()
	game.relations.target = id
	ui.nearby.target.clear()
	ui.nearby.age = 0.2
	process_vendor(game.visit_vendor(id))

func process_vendor(order:Dictionary):
	if order.has("seller"):
		infra.perform("stall",{"action":7,"id":order.seller})
	elif order.has("path"):
		send_motion(order)
	elif order.has("warning"):
		ui.notice(order.warning)

func refresh_nearby(data:Dictionary,delta:float):
	var panel = ui.nearby
	panel.elapsed += delta
	panel.enemy_elapsed += delta
	panel.age += delta
	var id:int = game.relations.target
	if id or panel.target.role>0:
		var due:bool = panel.age>=0.2 or panel.target.role!=id
		if due:
			panel.age = 0.0
		game.relations.target = panel.target.display(id,data.nearby,data.bot_headers,game.visuals.factions,
			game.visuals.get("portraits",{}),game.elements,ui.hud.textures,due,panel.launch.visible)
	var scan_near:bool = panel.panel.visible and panel.elapsed>=1.0
	var scan_enemies:bool = panel.enemy_elapsed>=1.0
	if not scan_near and not scan_enemies:
		return
	if scan_near:
		panel.elapsed = 0.0
	if scan_enemies:
		panel.enemy_elapsed = 0.0
	var options = data.auto_config.get(1)
	var enabled:bool = options is Dictionary and options.get(16,false)
	if not scan_near and not enabled and not panel.enemies.get_child(0).visible:
		return
	var rules:Dictionary = game.tables.rules.get(str(game.map_id),{})
	var people:Dictionary = game.relations.refresh(data,game.hero,game.players,rules.get("AllowPK",false),
		game.visuals.factions,enabled,scan_near,scan_enemies)
	panel.display(people,game.visuals.get("portraits",{}),ui.hud.textures)
