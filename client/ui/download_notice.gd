extends RefCounted

# The updater supplies a pack filename, never a request address.
static func describe(data:Dictionary) -> Dictionary:
	if data.get("reason")=="browser_storage":
		return {"download_notice":true,"title":"Không thể lưu tài nguyên",
			"content":"Không thể lưu dữ liệu trình duyệt. Hãy kiểm tra dung lượng và quyền lưu trữ.",
			"ok":{"op":"retry"},"cancel":null,"welcome":false}
	var missing:bool = data.get("reason")=="missing_pack"
	var retry:Dictionary = data.get("pack_retry",{})
	if not missing and retry.is_empty():
		return {}
	var name := str(data.get("progress",{}).get("file","")).get_slice("?",0).get_file()
	var text := "Có lỗi khi tải xuống File %s, "%name
	if missing:
		text += "hãy liên hệ với Admin hoặc hỗ trợ để được xử lý"
	else:
		text += "đang thử lại %d/%d lần."%[retry.attempt,retry.limit]
	# The existing startup error action exits on a missing mandatory file.
	return {"download_notice":true,"title":"Lỗi tải tài nguyên","content":text,
		"ok":{"op":"retry"} if missing else null,"cancel":null,"welcome":false}
