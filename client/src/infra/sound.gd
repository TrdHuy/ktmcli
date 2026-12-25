# Loa và micro.
extends "contract/sound.gd"

const Data = preload("../../libs/gamedata/src/module.gd")
const NO_MICROPHONE := "Không thể thu âm. Hãy kiểm tra quyền sử dụng micro."
var services
var frame:Data.Frame
# Kết quả các bản ghi vừa kết thúc, theo thứ tự: true là ghi được, false là hỏng.
var finished := []

func _init(source,shared:Data.Frame):
	services = source
	frame = shared

func mix(state:Dictionary,muted:bool) -> void:
	services.audio(state,muted)

func music(delta:float,level:int) -> void:
	services.background(delta,level,frame.phase)

func click(level:int) -> void:
	services.play_click(level)

func voice(command:Command) -> String:
	if not Command.VOICE.has(command.op):
		push_error("infra: %s không phải lệnh thoại"%command.op)
		return ""
	if services.connection.spectating:
		return ""
	match command.op:
		"voice_begin":
			return "" if services.start_voice() else NO_MICROPHONE
		"voice_stop":
			finish_recording()
		"voice_preview":
			services.recorder.preview()
		"voice_release":
			services.recorder.release()
			finished.clear()
		"voice_send","voice_download":
			return await services.exchange_voice(command.data.merged({"op":command.op},true))
	return ""

func finish_recording():
	finished.append(services.recorder.stop_recording())

# Bản ghi vừa kết thúc: true là ghi được, false là hỏng, null là không có tin. Mỗi tin đọc một lần.
# Mất micro giữa chừng thì kết thúc bản ghi như khi bấm dừng.
func next_recording():
	if services.recorder.recording and not services.recorder.input:
		finish_recording()
	return finished.pop_front()

# Chờ contract: chưa có hình dạng để báo ghi được hay hỏng, nên cửa này luôn trả rỗng.
func take_recording() -> Dictionary:
	next_recording()
	return {}
