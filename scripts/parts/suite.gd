# Nền của các bài kiểm chia ra từ check.gd cũ: chạy lần lượt từng hàm trong cases(), rồi báo đã chạy bao nhiêu.
extends SceneTree

const Touch = preload("res://tests/touch.gd")

class AidTransport extends "res://src/infra/network/driver.gd":
	var frames := []
	func write_frame(packet:PackedByteArray) -> Error:
		frames.append(packet)
		return OK

class WalkableLoot:
	const SIDE := 64
	var mask := PackedByteArray()
	func _init():
		# The first ten columns, x below 200, are open.
		mask.resize(SIDE*SIDE)
		for i in SIDE*10:
			mask[i] = 1
	func approach(hero:Vector2,target:Vector2) -> Vector2:
		return preload("res://src/game/world/coordinates.gd").approach(hero,target)
	func cells() -> Array:
		return [mask,SIDE,Vector2i(SIDE,SIDE)]
	func walkable(point:Vector2) -> bool:
		return KtmNavigation.new().walkable(cells(),point)

func server_frame(command:int,body:String) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(6)
	bytes.append_array(body.to_utf8_buffer())
	bytes.encode_u32(0,bytes.size()-4)
	bytes.encode_u16(4,command)
	return bytes

func packed_frame(command:int,data:PackedByteArray) -> PackedByteArray:
	var packet := server_frame(command,"")
	packet.append_array(data)
	packet.encode_u32(0,packet.size()-4)
	return packet

func _initialize():
	run.call_deferred()

func cases() -> Array[Callable]:
	return []

# Các bài đọc out/http/v2/world.zip. Máy không có gói nội dung (CI) thì bỏ qua và in tên ra.
func pack_cases() -> Array[Callable]:
	return []

func run():
	var list := cases()
	var skipped := pack_cases()
	if FileAccess.file_exists("res://../out/http/v2/world.zip"):
		list.append_array(skipped)
		skipped.clear()
	for case in list:
		await case.call()
	var name:String = get_script().resource_path.get_file().get_basename()
	# Hàm check_ viết ra mà không ai gọi thì bài này hỏng, để không có bài nào bị bỏ quên.
	var source:String = get_script().source_code
	for method in get_script().get_script_method_list():
		if method.name.begins_with("check_"):
			assert(RegEx.create_from_string("\\b%s\\b"%method.name).search_all(source).size()>1,"không ai gọi "+method.name)
	for case in skipped:
		print("SKIP ",name," ",case.get_method(),": không có out/http/v2/world.zip")
	print("PASS ",name," ",list.size()," bài, bỏ qua ",skipped.size())
	quit()
