extends "background_jobs.gd".Job
# Kiểm SHA một file ở luồng nền. Gói lớp của map tải và kiểm trong lúc đang chơi, băm trên luồng chính thì khựng một nhịp.
const Digest = preload("bundle_index.gd")
const Jobs = preload("background_jobs.gd")

var path := ""
var digest := ""
var size := 0
var valid := false

func execute():
	valid = Digest.matches(path,digest,size)

static func passes(file:String,item:Dictionary) -> bool:
	var work := new()
	work.path = file
	work.digest = item.sha256
	work.size = int(item.size)
	await Jobs.run(work)
	return work.valid
