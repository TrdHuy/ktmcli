extends RefCounted

# Transfers count retries after the first request. Decode failures count attempts.
static func retry(progress:Dictionary,id:int,attempt:int,limit:int,unpack:=false) -> bool:
	progress.erase("stage")
	progress.erase("retry_message")
	progress.map_title = "Lỗi giải nén" if unpack else "Lỗi tải tài nguyên"
	if not unpack and progress.get("response_code")==404:
		return false
	var action := "giải nén" if unpack else "tải"
	var retries := limit-1 if unpack else limit
	if attempt>retries:
		progress.map_error = "Không thể %s tài nguyên bản đồ %d sau %d lần. Vui lòng liên hệ hỗ trợ."%[action,id,attempt]
		return false
	progress.retry_message = "Lỗi %s tài nguyên bản đồ %d. Đang thử lại %d/%d."%[action,id,attempt,limit]
	return true
