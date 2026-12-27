extends "target_face.gd"

var avatar := Button.new()
var element := TextureRect.new()
var school := Label.new()
var bot := false
var source := {}
var pressed_source := {}
var picture := -1

func _ready():
	setup(true)
	place(element,Rect2(281.74,72.43,40,40))
	caption(school,Rect2(31.82,87.43,234.18,28),26)
	place(avatar,border.get_rect())
	avatar.mouse_filter = MOUSE_FILTER_STOP
	avatar.flat = true
	avatar.focus_mode = FOCUS_NONE
	for state in ["normal","hover","pressed","disabled"]:
		avatar.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	avatar.button_down.connect(func(): pressed_source = source)

func dress(next):
	super.dress(next)
	kit.caption(school,29)

func clear():
	super.clear()
	source = {}
	pressed_source = {}
	picture = -1
	avatar.disabled = true
	school.text = ""
	element.texture = null
	bot = false

func clicked() -> int:
	var valid := is_visible_in_tree() and not avatar.disabled and not bot and is_same(source,pressed_source)
	pressed_source = {}
	return role if valid and source.get(1)==role else 0

func display(id:int,peers:Dictionary,bots:Dictionary,factions:Dictionary,portraits:Dictionary,elements:Dictionary,
		textures:Dictionary,check:bool,available:bool) -> int:
	if id<=0:
		if role!=-1:
			clear()
		return 0
	var changed := role!=id
	if changed:
		clear()
		bot = not peers.has(id)
	var row:Dictionary = bots.get(id,{}) if bot else peers.get(id,{})
	if row.get(1)!=id:
		avatar.disabled = true
		if changed or check:
			clear()
			return 0
		return id
	role = id
	source = row
	visible = available
	avatar.disabled = bot
	if changed or not is_same(art,textures):
		decorate(textures)
		changed = true
	vitals(row,16)
	var faction:int = row.get(4,0)
	if changed or faction!=last_element:
		last_element = faction
		var group:Dictionary = factions.get(str(faction),{})
		school.text = group.get("Name","")
		var series:Dictionary = elements.get(int(group.get("Elemental",0)),{})
		element.texture = textures.get(series.icons[1]) if faction and series else null
		element.visible = element.texture!=null
	if changed or picture!=row.get(24,0):
		picture = row.get(24,0)
		var profile:Dictionary = portraits.get(str(picture),{})
		if changed or profile:
			icon.texture = textures.get(profile.get("SpriteName",""))
	return role
