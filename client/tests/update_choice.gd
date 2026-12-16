extends RefCounted

# The reference comparison uses small checksum tokens. Expand them to the
# catalog's digest width and preserve case to exercise the real comparisons.
static func catalog(info:Dictionary) -> Dictionary:
	var digest:String = info.LoadingResourceScreen.MD5
	var data := {"schema":1,"min_app":int(info.Application.VerCode),"max_app":100,
		"version":"v"+info.Resource.VerCode,"packs":{},
		"loading":{"url":"loading.png","size":8,"sha256":"0".repeat(64),"md5":digest.rpad(32,"0")}}
	for name in ["world","actors"]:
		data.packs[name] = {"url":name+".zip","size":1,"group":"required","sha256":"1".repeat(64)}
	return data

static func run(index,decision,local:Dictionary,remote:Dictionary,expected:int):
	var version := int(local.Application.VerCode)
	var installed := catalog(local)
	var incoming := catalog(remote)
	assert(index.valid(installed,version))
	assert(index.update_result(installed,incoming,version)==expected)
	assert(index.requires_app(incoming,version)==(expected==decision.APP))
	if expected==decision.APP:
		assert(not index.valid(incoming,version))
		return
	assert(index.valid(incoming,version))
	assert(index.needs_confirmation(installed,incoming,version)==(expected!=decision.PLAY))
	assert(index.Startup.changed(installed,incoming.loading)==(expected in [decision.SCREEN,decision.BOTH]))
