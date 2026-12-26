# Cửa của nhật ký đo thời gian. Số đo của từng lệnh do session.gd ghi thẳng vào load_performance.gd.
extends "contract/trace.gd"

var perf

func _init(source):
	perf = source

func boot(query:String) -> void:
	perf.boot(query)

func enabled() -> bool:
	return perf.enabled

func journey() -> int:
	return perf.active

func begin(kind:String) -> void:
	perf.begin(kind)

func ensure_enter() -> void:
	perf.ensure_enter()

func loading(map_id:int) -> void:
	perf.loading(map_id)

func mark(stage:String) -> void:
	perf.mark(stage)

func finish(result:String) -> void:
	perf.finish(result)

func prepared_boot(flow:int,measure:Dictionary) -> void:
	perf.prepared_boot(flow,measure)

func prepared_region(flow:int,measure:Dictionary) -> void:
	perf.prepared(flow,measure)

func resources(measure:Dictionary) -> void:
	perf.resources(measure)

func blocked(reason:String) -> void:
	perf.blocked_by(reason)

func reveal(hero:Vector2) -> void:
	perf.reveal(hero)

func moved(hero:Vector2) -> void:
	perf.movement(hero)
