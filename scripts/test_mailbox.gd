extends SceneTree

# Keep protocol checks local, including the UI events and session transport.
class Capture extends "res://src/infra/network/driver/session.gd":
	var frames := []
	func write_frame(packet:PackedByteArray) -> Error:
		frames.append(packet)
		return OK

class Scene extends "res://app/main.gd":
	func _ready():
		infra.connection.driver.free()
		infra.connection.driver = Capture.new()
		add_child(infra)
		add_child(post)
		post.world.add_child(game)
		add_child(ui)
		flow.phase = "playing"
		infra.connection.phase = "playing"
		game.display = preload("res://src/game/display.gd").load_values("",true)

	func _process(_delta):
		pass

func _initialize():
	call_deferred("verify")

const Wire = preload("res://tests/social_wire.gd")
const Codec = preload("res://src/infra/network/driver/proto.gd")
var scene := Scene.new()

func click(button:Button,expected:Array):
	var driver = scene.infra.connection.driver
	button.pressed.emit()
	for action in scene.ui.drain():
		scene.handle(action)
	if expected:
		assert(driver.frames.size()==1 and Wire.sent(driver)==expected)
	assert(driver.frames.is_empty())

func deliver(code:int,body):
	var session = scene.infra.connection
	session.driver.ingest(Wire.frame(code,body))
	var state:Dictionary = session.snapshot()
	if state.mail:
		scene.ui.mail.receive(scene.game.letter(state.mail,scene.item_context()))
	return state

func verify():
	root.size = Vector2i(1280,720)
	root.add_child(scene)
	var ui = scene.ui
	ui.open({})
	var ready := {"phase":"playing","role":9,"enabled":true,"name":"Reader"}
	ui.show_session(ready)
	var box = ui.mail
	var driver = scene.infra.connection.driver
	driver.active = true
	driver.role_id = 9
	driver.character = Codec.initial("role_data")
	driver.character[1] = 9
	var letters := PackedByteArray()
	Codec.append_value(letters,1,"mail_data",{1:7,3:"Team",10:1,11:"First",13:15,14:20})
	Codec.append_value(letters,1,"mail_data",{1:8,3:"Team",11:"Next"})
	var body := Codec.encode("mail_data",{1:7,12:"A",15:[{2:37,9:3}]})
	click(box.launch,[365,"9"])
	assert(not box.panel.visible)
	deliver(365,letters)
	assert(box.panel.visible and not box.selected and box.rows.item_count==2)
	var old = box.rows.entries[7].card
	click(old,[366,"9:7"])
	deliver(366,body)
	assert(box.selected==7 and not box.claim.disabled and box.slots.get_child_count()==1)
	click(box.launch,[365,"9"])
	deliver(365,letters)
	assert(box.selected==7 and box.rows.entries[7].card==old and box.claim.disabled)
	click(old,[366,"9:7"])
	deliver(366,body)
	ui.show_session({"phase":"loading_region","enabled":false,"role":9})
	assert(not box.is_visible_in_tree())
	ui.show_session(ready)
	assert(box.panel.visible and box.selected==7 and not box.claim.disabled)
	click(box.remove,[368,"9:7"])
	assert(deliver(368,"9:7:-101").tip.contains("chưa nhận"))
	assert(box.selected==7 and box.slots.get_child_count()==1)
	for error in [-100,-110,-115,-120,-121,-125,-130,-140]:
		click(box.claim,[367,"9:7"])
		assert(not deliver(367,"%d:9:7"%error).tip.is_empty())
		assert(not box.claim.disabled and driver.mail.letters[7][10]==1)
	click(box.claim,[367,"9:7"])
	click(box.close,[])
	assert(not box.panel.visible and not box.selected and not box.rows.item_count)
	assert(box.message.text.is_empty() and box.slots.get_child_count()==0)
	deliver(367,"1:9:7")
	assert(not box.panel.visible and not box.rows.item_count and driver.mail.letters[7][10]==0)
	click(box.launch,[365,"9"])
	var refreshed := PackedByteArray()
	Codec.append_value(refreshed,1,"mail_data",{1:7,3:"Team",8:1,11:"First"})
	deliver(365,refreshed)
	assert(not box.selected and box.rows.item_count==1)
	click(old,[])
	click(box.rows.entries[7].card,[366,"9:7"])
	deliver(366,Codec.encode("mail_data",{1:7,12:"A"}))
	assert(box.claim.disabled and not box.remove.disabled and box.message.text=="A")
	click(box.claim,[])
	click(box.remove,[368,"9:7"])
	deliver(368,"9:7:1")
	assert(not box.rows.item_count and box.remove.disabled and box.message.text.is_empty())
	ui.show_session({"phase":"lost","enabled":false,"role":9})
	assert(not box.panel.visible and not driver.frames)
	scene.free()
	print("PASS mailbox flow, 365-368, transfer, errors, late claim and fresh actions after close")
	quit()
