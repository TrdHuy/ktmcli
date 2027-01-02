# File lắp ráp của infra: services.gd nối phiên, gói nội dung, loa và micro; bốn cửa bọc lại nó.
# Bốn cửa dùng chung một Frame: Connection ghi, Content và Sound đọc phase của khung hiện tại.
extends "contract/infra.gd"

const Data = preload("../../libs/gamedata/src/module.gd")
var services
var frame := Data.Frame.new()
var link
var packs
var speaker
var machine

# Test đưa vào một services khác để giữ lại bảng session() gốc và so với Frame.
func _init(source=null):
	services = source if source else preload("services.gd").new()
	link = preload("connection.gd").new(services,frame)
	packs = preload("content.gd").new(services,frame)
	speaker = preload("sound.gd").new(services,frame)
	machine = preload("device.gd").new(services)
	add_child(services)

func _ready():
	services.trace.boot(services.browser_query())
	machine.keep_bright()

func _process(_delta:float):
	packs.measure_bonus()

func connection() -> Connection:
	return link

func content() -> Content:
	return packs

func sound() -> Sound:
	return speaker

func device() -> Device:
	return machine
