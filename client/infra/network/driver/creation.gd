extends RefCounted

const Core = preload("res://infra/network/driver/core_roles.gd")

enum NameResult {
	ACCEPTED = 1, SERVER_CLOSED = -2, INVALID = -3, TAKEN = -4,
	ALREADY_JOINED = -1010, GUILD_TAKEN = -1011,
}

static func villages(reply:String) -> Array:
	var native := Core.shared()
	if not native:
		return script_villages(reply)
	var actual = native.villages(reply)
	if Core.mode=="native":
		return actual
	var expected = script_villages(reply)
	Core.check("villages",actual,expected)
	return expected

static func script_villages(reply:String) -> Array:
	var ids := []
	for field in reply.split(":"):
		field = field.strip_edges()
		if not field.is_valid_int():
			return []
		var id := field.to_int()
		if id < -2147483648 or id > 2147483647:
			return []
		ids.append(id)
	return ids

static func request(identity:String,sex:int,nickname:String,server:int,village:int) -> String:
	var native := Core.shared()
	if not native:
		return script_request(identity,sex,nickname,server,village)
	var actual = native.create_role(identity,sex,nickname,server,village)
	if Core.mode=="native":
		return actual
	var expected = script_request(identity,sex,nickname,server,village)
	Core.check("request",actual,expected)
	return expected

static func script_request(identity:String,sex:int,nickname:String,server:int,village:int) -> String:
	return "%s:%d:0:%s$:%d:%d"%[identity,sex,nickname.strip_edges(),server,village]

static func error(reply:String) -> String:
	var code := reply.get_slice(":",0)
	if not code.is_valid_int():
		return "Lỗi chưa xác định!"
	match code.to_int():
		NameResult.SERVER_CLOSED: return "Máy chủ hiện tại đã đầy, không thể thao tác được. Hãy chọn một máy chủ khác."
		NameResult.INVALID: return "Tên nhân vật có chứa ký tự đặc biệt, hãy chọn một tên khác."
		NameResult.TAKEN: return "Tên nhân vật đã tồn tại, hãy chọn một tên khác và thử lại."
		-5: return "Lỗi chưa xác định!"
		-7:
			var ticks := int(reply.get_slice(":",1))
			if ticks>0:
				return "Thao tác quá nhanh, vui lòng đợi %ds và tiến hành thử lại."%floori(ticks/1000.0)
			return "Thao tác quá nhanh, hãy thử lại sau giây lát."
	return "" if code.to_int()>0 else "Tên nhân vật đã tồn tại, vui lòng chọn một tên khác."
