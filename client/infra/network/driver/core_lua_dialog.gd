extends "res://infra/network/driver/lua_dialog.gd"

const Layouts = preload("res://infra/network/driver/layouts.gd")
const INPUT := {50005:"g2_c_lua_npcdialog",50030:"g2_c_lua_item_dialog"}
const OUTPUT := {50006:"c2_g_lua_npcdialog",50031:"c2_g_lua_item_dialog"}

var bridge:RefCounted
var codec:RefCounted
var pending := false
var announced := {}

func _init():
	codec = KtmProtobufCodec.new()
	var types := {}
	var defaults := {}
	for name in INPUT.values()+OUTPUT.values()+["dialog_item_selection_info"]:
		types[name] = Layouts.TYPES[name]
		if Layouts.INITIAL.has(name):
			defaults[name] = Layouts.INITIAL[name]
	if codec.configure(types,defaults):
		bridge = KtmDialog.new()

func mark(code:int):
	if not announced.has(code):
		print("KTM_DIALOG native ",code)
		announced[code] = true

func reset():
	super.reset()
	bridge.reset()
	pending = false

func receive(command:int,body:PackedByteArray):
	if command!=50033 and not INPUT.has(command):
		return
	# Closing resets the script state. Run it before queuing the native close.
	var data = {} if command==50033 else codec.decode_message(INPUT[command],Proto.unwrap(body),[])
	if data!=null:
		bridge.receive(command,data,catalog)
	pending = true

func take(residents:Dictionary) -> Dictionary:
	if not pending:
		return {}
	pending = false
	var view:Dictionary = bridge.take(residents)
	if view:
		mark(50033 if view.has("close") else (50030 if view.has("item_id") else 50005))
	return view

func reply(data:Dictionary) -> Dictionary:
	var fields:Array = bridge.reply(data)
	var packet := {}
	if fields:
		var body = codec.encode_message(OUTPUT[fields[0]],fields[1])
		if body is PackedByteArray:
			packet = {"command":fields[0],"body":body}
			mark(fields[0])
		else:
			push_error("KTM_DIALOG encoding failed")
	return packet
