extends RefCounted

# The updater supplies a pack filename, never a request address.
static func fatal(reason:String) -> bool:
	return reason in ["catalog","activation"] or reason.begins_with("verification ")

static func describe(data:Dictionary) -> Dictionary:
	if data.get("reason")=="app_update":
		var message:String = data.get("hint","")
		if message.is_empty():
			message = "Cần cập nhật ứng dụng lên phiên bản %d trở lên để tiếp tục."%data.minimum
		return {"download_notice":true,"title":"Cập nhật ứng dụng","content":message,
			"ok":{"op":"answer_app_update","accepted":true},
			"cancel":{"op":"answer_app_update","accepted":false},"welcome":false}
	if data.get("web_retry",false):
		return {"download_notice":true,"title":"Lỗi tải tài nguyên",
			"content":"Không tải được danh sách tài nguyên. Bấm Đồng ý để thử lại.",
			"ok":{"op":"retry"},"cancel":null,"welcome":false}
	if data.get("reason")=="browser_storage":
		return {"download_notice":true,"title":"Không thể lưu tài nguyên",
			"content":"Không thể lưu dữ liệu trình duyệt. Hãy kiểm tra dung lượng và quyền lưu trữ.",
			"ok":{"op":"retry"},"cancel":null,"welcome":false}
	# MainGame.cs:378. Unity quits here. Trying again costs nothing, so the
	# button restarts the check instead.
	if data.get("phase")=="error" and fatal(data.get("reason","")):
		return {"download_notice":true,"title":"Lỗi nghiêm trọng",
			"content":"Không thể tải dữ liệu bản cập nhật, xin hãy thử khởi động lại trò chơi. Nếu vẫn không được, xin hãy liên hệ với hỗ trợ để được trợ giúp!",
			"ok":{"op":"retry"},"cancel":null,"welcome":false}
	var missing:bool = data.get("reason")=="missing_pack"
	var exhausted:bool = data.get("reason")=="pack_exhausted"
	var retry:Dictionary = data.get("pack_retry",{})
	if not missing and not exhausted and retry.is_empty():
		return {}
	var name := str(data.get("progress",{}).get("file","")).get_slice("?",0).get_file()
	if data.get("archive_error",false):
		if exhausted:
			return {"download_notice":true,"title":"Lỗi tải tài nguyên",
				"content":"Có lỗi giải nén File %s, đã thử tải lại %d lần nhưng không có tác dụng. Hãy liên hệ với Admin hoặc hỗ trợ để được trợ giúp!"%[name,data.attempts],
				"ok":{"op":"retry"},"cancel":null,"welcome":false}
		if retry:
			return {"download_notice":true,"title":"Lỗi giải nén",
				"content":"Giải nén %s bị lỗi. Đang thử tải lại %d/%d lượt."%[name,retry.attempt,retry.limit],
				"ok":null,"cancel":null,"welcome":false}
	var text := "Có lỗi khi tải xuống File %s, "%name
	if missing:
		text += "hãy liên hệ với Admin hoặc hỗ trợ để được xử lý"
	elif exhausted:
		text += "đã thử %d lần nhưng không có tác dụng. Hãy liên hệ với Admin hoặc hỗ trợ để được trợ giúp!"%data.attempts
	else:
		text += "đang thử lại %d/%d lần."%[retry.attempt,retry.limit]
	# Confirming a terminal file error exits. Temporary retries have no button.
	return {"download_notice":true,"title":"Lỗi tải tài nguyên","content":text,
		"ok":{"op":"retry"} if missing or exhausted else null,"cancel":null,"welcome":false}
