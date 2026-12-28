## Six independent players. Slot 1 keeps the original v11 directory intact.
## Previewing cards reads only the small progress files, with a one-time fallback for old accounts.
extends RefCounted
const Profile := preload("res://game/profile.gd")
const D := preload("res://sim/catalog.gd")
const LIMIT := 6
const UNSELECTED := 0
var current
var root: String
var _profiles := {}


func _init(directory := "user://defense"):
	root = directory
	var selected := 1
	if root:
		var index := _summary_file(root.path_join("players.json"))
		if index.get("active") is int:
			if index.active == UNSELECTED:
				selected = UNSELECTED
			elif exists(index.active):
				selected = index.active
	current = _open(selected) if selected else Profile.new("", UNSELECTED)


static func valid(number: int) -> bool:
	return number >= 1 and number <= LIMIT


func _directory(number: int) -> String:
	if not root or number == 1:
		return root
	return root.path_join("players").path_join(str(number))


func _summary_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return {}
	return D.numbers(parser.data)


func exists(number: int) -> bool:
	if not valid(number):
		return false
	if _profiles.has(number):
		return true
	if not root:
		return false
	var path := _directory(number)
	for key in _player_keys():
		if FileAccess.file_exists(path.path_join(key + ".json")):
			return true
	return false


func overview(number: int) -> Dictionary:
	if not exists(number):
		return {}
	if _profiles.has(number):
		return _profiles[number].overview()
	var data := _summary_file(_directory(number).path_join("progress.json"))
	# A v1 directory may have only independent stage files.
	if not data.has("last_stage") or data.get("layout") != Profile.LAYOUT:
		return _open(number).overview()
	return data


func _open(number: int):
	if not _profiles.has(number):
		_profiles[number] = Profile.new(_directory(number), number)
	return _profiles[number]


func select_player(number: int, manual: bool, requested_name: String) -> Dictionary:
	if not valid(number) or (manual and not exists(number)):
		return {"error": "存档编号无效。"}
	var fresh := not exists(number)
	var profile = _open(number)
	var battle = profile.pinned_battle() if manual else profile.last_battle()
	if manual and not battle:
		return {"error": "手动存档损坏或不可用。可以继续读取自动进度。"}
	var old_name: String = profile.callsign
	var label := Profile.clean_name(requested_name)
	profile.callsign = "" if label == "玩家 %02d" % number else label
	if (fresh or profile.callsign != old_name) and not profile.save_progress():
		profile.callsign = old_name
		if fresh:
			_profiles.erase(number)
		return {"error": "无法保存玩家档案，请检查磁盘空间。"}
	# Persist the last active player only after the requested state is usable.
	if number != current.number and not _set_active(number):
		return {"error": "无法切换玩家，当前进度已保留。"}
	current = profile
	return {"game": battle}


## The global index shares a folder with slot 01 but is not owned by it.
## Saving the index must never open (or recreate) a deleted player.
func _set_active(number: int) -> bool:
	return not root or Profile.write_json(root.path_join("players.json"), {"active": number})


static func _player_keys() -> Array:
	return ["progress", "preferences", "manual", "range"] + D.STAGES


func delete_player(number: int) -> String:
	if not exists(number):
		return "该位置没有可删除的存档。"
	var active: bool = number == current.number
	if root:
		var error := _delete_files(number, active)
		if not error.is_empty():
			return error
	if _profiles.has(number):
		# Any remaining reference to the former player is now memory-only.
		_profiles[number].directory = ""
		_profiles.erase(number)
	if active:
		current = Profile.new("", UNSELECTED)
	return ""


## Only touch known files in this slot. Never remove the directory: slot 01
## contains players.json, the other five slots and possibly user backups.
func _delete_files(number: int, active: bool) -> String:
	var path := _directory(number)
	var directory := DirAccess.open(path)
	if not directory:
		return "无法访问存档目录。"
	if number != 1:
		var base := DirAccess.open(root)
		var children := DirAccess.open(root.path_join("players"))
		if not base or not children or base.is_link("players") or children.is_link(str(number)):
			return "无法安全确认存档目录。"
	var pending := {}
	for key in _player_keys():
		for suffix in [".json", ".json.tmp"]:
			var filename: String = key + suffix
			var file_path := path.path_join(filename)
			if directory.is_link(filename) or directory.dir_exists(filename):
				return "存档位置异常，未删除任何文件。"
			if not FileAccess.file_exists(file_path):
				continue
			var handle := FileAccess.open(file_path, FileAccess.READ)
			if not handle:
				return "无法读取存档，请检查文件权限。"
			var length := handle.get_length()
			var data := handle.get_buffer(length)
			handle.close()
			if data.size() != length:
				return "无法完整读取存档，已取消删除。"
			pending[file_path] = data
	# Retain the exact bytes until every removal and the index write succeed.
	var removed := {}
	for file_path in pending:
		if DirAccess.remove_absolute(file_path) != OK:
			return _restore_files(removed)
		removed[file_path] = pending[file_path]
	if active and not _set_active(UNSELECTED):
		return _restore_files(removed)
	return ""


func _restore_files(removed: Dictionary) -> String:
	var restored := true
	for file_path in removed:
		var handle := FileAccess.open(file_path, FileAccess.WRITE)
		if not handle:
			restored = false
			continue
		handle.store_buffer(removed[file_path])
		handle.flush()
		if handle.get_error() != OK:
			restored = false
		handle.close()
	if not restored:
		return "删除失败，部分存档文件未能恢复，请检查磁盘空间和文件权限。"
	return "删除失败，存档已保留。请检查文件权限后重试。"
