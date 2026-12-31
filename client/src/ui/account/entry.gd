# Cửa của ba màn đăng nhập, chọn và tạo nhân vật. form.gd là phần thân, phần này đặt chỗ và đổi tên màn.
extends "contract/entry.gd"

var form := preload("form.gd").new()

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(form)

func decorate(sheet:Texture2D) -> void:
	form.decorate(sheet)
	if theme:
		form.dress(theme)

func set_logo(picture:Texture2D) -> void:
	form.login_logo.texture = picture

func logo() -> Texture2D:
	return form.login_logo.texture

func set_roster_art(art:Dictionary) -> void:
	form.skins = art.get("skins",{})
	if art:
		form.picker.intros = art.get("clips",[])
		form.picker.sheets = art.get("sheets",[])

func set_factions(factions:Dictionary) -> void:
	form.factions = factions

func layout(view:Vector2) -> void:
	form.position = Vector2(view.x/2-(4 if form.op=="leave" else 322),view.y-78)
	form.layout_login(view)

func show_phase(phase:String,choices:Array,villages:Array) -> void:
	form.display(phase,choices,villages)

func show_waiting_roster(skins:Dictionary) -> bool:
	return not form.frame.visible and form.await_roster(skins)

func hide_login() -> void:
	form.login.hide()

func screen() -> Screen:
	if form.login.is_visible_in_tree():
		return Screen.LOGIN
	if form.frame.is_visible_in_tree():
		match form.op:
			"select": return Screen.SELECT
			"create": return Screen.CREATE
	return Screen.NONE

func offer_remember(available:bool) -> void:
	form.remember.visible = available

func prefill(user:String,password:String) -> void:
	form.prefill({"user":user,"password":password})

func clear_credentials() -> void:
	form.clear_credentials()

func forget(user:String) -> void:
	if form.user.text==user:
		form.clear_credentials()

func has_error() -> bool:
	return not form.selection_error.is_empty()

func take_error() -> Dictionary:
	return form.take_selection_error()

func drain() -> Array:
	return form.drain()
