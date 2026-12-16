extends RefCounted
# Only these fixed names may participate in a profile replacement.
const FILES := ["records.json", "build.cfg", "settings.cfg", "run_save.json"]
const LIMIT := 8388608
const MARKER := "restore.pending"

static func parse(text: String):
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null

static func read_file(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > LIMIT:
		return ""
	return f.get_as_text()

static func write_file(path: String, text: String) -> bool:
	return write_bytes(path,text.to_utf8_buffer())

static func copy_previous(source: String, target: String) -> bool:
	var f := FileAccess.open(source,FileAccess.READ)
	if not f or f.get_length() > LIMIT: return false
	var bytes := f.get_buffer(f.get_length())
	return bytes.size() == f.get_length() and write_bytes(target,bytes)

static func write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var temp := path + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if not f:
		return false
	f.store_buffer(bytes)
	f.flush()
	var ok := f.get_error() == OK and f.get_position() == bytes.size()
	f.close()
	return ok and DirAccess.rename_absolute(temp, path) == OK

static func sync() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.force_fs_sync()

static func remove(path: String) -> bool:
	return not FileAccess.file_exists(path) or DirAccess.remove_absolute(path) == OK

# Each previous file is copied before the marker is published. An interrupted
# import can be rolled back repeatedly, including after another interruption.
static func recover(dir: String) -> bool:
	var marker := dir.path_join(MARKER)
	if not FileAccess.file_exists(marker):
		return true
	var mask := read_file(marker)
	if mask.length() != FILES.size() or not mask.replace("1","").replace("0","").is_empty():
		return false
	for i in FILES.size():
		var path := dir.path_join(FILES[i])
		if mask[i] == "1":
			var previous := path + ".previous"
			if not copy_previous(previous,path):
				return false
		elif not remove(path):
			return false
	var done := remove(marker)
	sync()
	return done

static func replace_profile(dir: String, files: Dictionary) -> bool:
	if dir.is_empty() or not recover(dir):
		return false
	var mask := ""
	for name in FILES:
		var path := dir.path_join(name)
		var exists := FileAccess.file_exists(path)
		mask += "1" if exists else "0"
		if exists and not copy_previous(path,path + ".previous"):
			return false
	var marker := dir.path_join(MARKER)
	if not write_file(marker, mask):
		return false
	for name in FILES:
		var path := dir.path_join(name)
		if not (write_file(path, files[name]) if files.has(name) else remove(path)):
			recover(dir)
			return false
	if not remove(marker):
		recover(dir)
		return false
	sync()
	return true
