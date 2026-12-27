extends RefCounted

static var roles_core := KtmRoles.new()

enum NameResult {
	ACCEPTED = 1, SERVER_CLOSED = -2, INVALID = -3, TAKEN = -4,
	ALREADY_JOINED = -1010, GUILD_TAKEN = -1011,
}

static func villages(reply:String) -> Array:
	return roles_core.villages(reply)

static func request(identity:String,sex:int,nickname:String,server:int,village:int) -> String:
	return roles_core.create_role(identity,sex,nickname,server,village)

# Máy chủ chỉ từ chối tên và vẫn giữ kết nối: người chơi sửa tên rồi gửi lại. Máy chủ đầy thì phải chọn máy chủ khác.
static func can_retry(reply:String) -> bool:
	var code := reply.get_slice(":",0)
	return code.is_valid_int() and code.to_int()<=0 and code.to_int()!=NameResult.SERVER_CLOSED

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
