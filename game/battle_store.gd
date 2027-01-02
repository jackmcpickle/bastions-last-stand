class_name BattleStore
extends RefCounted

## Battles the player has not finished, one file for each side and level and for Endless play.
## They stay on this device: save codes and online saves carry progress, not battles.

const ENDLESS := "endless"
const CHECKSUM := 32

## Where the files lie. "" keeps nothing, which is what the tests start with.
static var folder := "user://battles"


## What a battle goes by. A null level is Endless play.
static func key(level: LevelData, side: String) -> String:
	return "%s_%s" % [side if side else "none", level.id if level else ENDLESS]


static func has(name: String) -> bool:
	return folder != "" and FileAccess.file_exists(_path(name))


## A file is a checksum and the battle. It is written beside the old one and then takes its
## place, so a crash leaves one whole.
static func write(name: String, battle: Dictionary) -> bool:
	if folder == "":
		return false
	DirAccess.make_dir_recursive_absolute(folder)
	var draft := _path(name) + ".new"
	var file := FileAccess.open(draft, FileAccess.WRITE)
	if not file:
		return false
	var bytes := var_to_bytes(battle)
	file.store_buffer(_checksum(bytes))
	file.store_buffer(bytes)
	file.close()
	return file.get_error() == OK and DirAccess.rename_absolute(draft, _path(name)) == OK


## The battle, or an empty dictionary without one or with a file that makes no sense.
static func read(name: String) -> Dictionary:
	if not has(name):
		return {}
	var file := FileAccess.get_file_as_bytes(_path(name))
	var bytes := file.slice(CHECKSUM)
	if bytes.is_empty() or file.slice(0, CHECKSUM) != _checksum(bytes):
		return {}
	var battle: Variant = bytes_to_var(bytes)
	return battle if battle is Dictionary else {}


static func erase(name: String) -> void:
	if has(name):
		DirAccess.remove_absolute(_path(name))


## For a game that is reset. Progress that only changes, by switching sides, a save code or
## an online save, leaves them: a battle on a level that is locked again just cannot be opened.
static func erase_all() -> void:
	if folder == "" or not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))


static func _checksum(bytes: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(bytes)
	return hashing.finish()


static func _path(name: String) -> String:
	return folder.path_join(name + ".battle")
