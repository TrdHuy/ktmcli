# Cửa của một chuyến đi: itinerary.gd giữ tuyến và các mốc chờ, travel.gd giữ bảng nối map.
extends "contract/trip.gd"

var itinerary := preload("itinerary.gd").new()
var links:RefCounted

func configure(data:Dictionary) -> void:
	links = preload("travel.gd").new(data)

func ready() -> bool:
	return links!=null

func group(name:String) -> Array:
	return links.definitions.get("groups",{}).get(name,{}).get("maps",[]) if links else []

func start(goods:Array,here:int,goals:Array,npc:int) -> Dictionary:
	if not links:
		return itinerary.fail("Không tìm thấy đường đi tương ứng!")
	return itinerary.start(links,goods,here,goals,npc)

func stop() -> void:
	itinerary.stop()

func active() -> bool:
	return not itinerary.path.is_empty()

func path() -> Array:
	return itinerary.path

func set_target(point:Vector2) -> void:
	itinerary.target = point

func transferring() -> bool:
	return itinerary.waiting_map!=-1

func tick(goods:Array,here:int,hero:Vector2,busy:bool,now:float) -> Dictionary:
	return itinerary.tick(links,goods,here,hero,busy,now)

func advanced() -> bool:
	return itinerary.advancing

func entering(role:int,now:float) -> void:
	itinerary.entering(now,role)

func entered(here:int,role:int,now:float) -> void:
	itinerary.region = here
	itinerary.entered(now,role)

func request_id(here:int,goal:int) -> int:
	return itinerary.request_id(here,goal)

func rejected(here:int,reply:Dictionary,now:float) -> void:
	itinerary.rejected(here,reply,now)

func first_steps(ground:Ground,here:int,hero:Vector2) -> Array:
	return itinerary.entry_path(links,ground,here,hero)

func trace() -> void:
	itinerary.diagnostics = true
