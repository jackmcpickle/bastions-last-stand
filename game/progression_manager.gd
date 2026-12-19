extends Node

## Global progression tracking and level unlocking system

signal level_unlocked(level_id: String)
signal level_completed(level_id: String, stars: int, difficulty: String)
signal chapter_unlocked(chapter_id: String)
## The side, the ranks or the points earned changed.
signal talents_changed

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const SAVE_PATH = "user://progression.save"

# Progression state
var unlocked_levels: Array[String] = ["ch1_lv1"]
var completed_levels: Dictionary = {}  # {level_id: {difficulty: stars}}
var unlocked_chapters: Array[String] = ["chapter_1"]
var total_gold: int = 0
## "light", "dark" or "" before the choice. Stored in `talents`; assigning it is the same
## as calling `talents.choose_side`, so it cannot replace a side that is already set.
var current_faction: String:
	get:
		return talents.side
	set(value):
		talents.choose_side(value)
var talents := TalentProgress.new()
var story_seen: Array[String] = []
var codex := CodexProgress.new()
var save_path := SAVE_PATH  # Tests point this at a throwaway file

# Current session
var current_level = null  # Will be LevelData
var current_difficulty: String = "normal"
var last_battle_result = null

# Chapter/level data cache
var all_chapters: Array = []

# The save file that must be copied to a backup before it is written over
var _backup_before_write := ""


func _ready() -> void:
	_load_chapter_data()
	load_progression()


func _load_chapter_data() -> void:
	var ch1 = load("res://resources/levels/chapter_1.tres")
	var levels_ch1: Array = [
		_create_level(
			"ch1_lv1",
			"First Steps",
			"chapter_1",
			0,
			"Face your first wave of enemies. Learn tower placement basics.",
			["archer_tower"],
			["grunt"]
		),
		_create_level(
			"ch1_lv2",
			"Speed Threat",
			"chapter_1",
			1,
			"Fast enemies require defensive positioning. Use slowing towers!",
			["archer_tower", "frost_tower"],
			["grunt", "runner", "swarm_queen"]
		),
		_create_level(
			"ch1_lv3",
			"Rush Defense",
			"chapter_1",
			2,
			"Intense waves test your tower network. Adapt and survive!",
			["archer_tower", "cannon_tower"],
			["grunt", "runner", "swarm_queen"]
		),
	]
	ch1.set("levels", levels_ch1)
	var ch2 = load("res://resources/levels/chapter_2.tres")
	var levels_ch2: Array = [
		_create_level(
			"ch2_lv1",
			"Heavy Units",
			"chapter_2",
			0,
			"Tanks arrive. Single-target towers struggle. Use AOE!",
			["cannon_tower", "lightning_tower"],
			["grunt", "tank", "healer", "frost_wyrm"]
		),
		_create_level(
			"ch2_lv2",
			"Mixed Army",
			"chapter_2",
			1,
			"Balanced enemy composition. Adapt your tower mix.",
			["archer_tower", "cannon_tower", "frost_tower"],
			[
				"grunt",
				"runner",
				"tank",
				"shielded",
				"splitter",
				"phase_phantom",
				"siege_golem",
				"battering_ram",
			]
		),
		_create_level(
			"ch2_lv3",
			"Air Raid",
			"chapter_2",
			2,
			"Flying enemies bypass ground defenses. Plan your towers carefully.",
			["lightning_tower", "flame_tower"],
			["flyer", "grunt"]
		),
		_create_level(
			"ch2_lv4",
			"Swarm Onslaught",
			"chapter_2",
			3,
			"Massive numbers require area control. Build wide!",
			["cannon_tower", "flame_tower"],
			["grunt", "runner"]
		),
	]
	ch2.set("levels", levels_ch2)
	var ch3 = load("res://resources/levels/chapter_3.tres")
	var levels_ch3: Array = [
		_create_level(
			"ch3_lv1",
			"Shadow Strike",
			"chapter_3",
			0,
			"Invisible enemies move unseen. Detection and AOE prevail.",
			["cannon_tower", "lightning_tower", "support_tower"],
			[
				"stealth",
				"grunt",
				"shielded",
				"regen",
				"necromancer",
				"phase_phantom",
				"siege_golem",
				"battering_ram",
			]
		),
		_create_level(
			"ch3_lv2",
			"Siege",
			"chapter_3",
			1,
			"Enemies destroy walls. Rebuild defenses strategically.",
			["cannon_tower", "frost_tower"],
			[
				"breaker",
				"tank",
				"shielded",
				"splitter",
				"regen",
				"siege_golem",
				"battering_ram",
			]
		),
		_create_level(
			"ch3_lv3",
			"Boss Battle",
			"chapter_3",
			2,
			"Final confrontation. Everything you learned matters.",
			["archer_tower", "cannon_tower", "lightning_tower"],
			["boss_golem", "iron_colossus"]
		),
	]
	ch3.set("levels", levels_ch3)
	all_chapters = [ch1, ch2, ch3]
	var start := 1
	for level in campaign_levels():
		level.wave_start = start
		level.wave_end = start + CAMPAIGN.ROUNDS - 1
		start += CAMPAIGN.ROUNDS


func campaign_levels() -> Array[LevelData]:
	var levels: Array[LevelData] = []
	for chapter in all_chapters:
		levels.append_array(chapter.levels)
	return levels


func next_level(level: LevelData) -> LevelData:
	var levels := campaign_levels()
	var index := levels.find(level)
	if index < 0 or index + 1 >= levels.size():
		return null
	var following := levels[index + 1]
	return following if is_level_unlocked(following.id) else null


func best_stars(level: LevelData) -> int:
	var best := 0
	for difficulty in level.difficulty_modifiers:
		best = maxi(best, get_level_stars(level.id, difficulty))
	return best


func _create_level(
	level_id: String,
	display_name: String,
	chapter_id: String,
	level_in_chapter: int,
	description: String,
	recommended_towers: Array[String],
	enemy_types: Array[String]
) -> Resource:
	var LevelDataClass = load("res://resources/level_data.gd")
	var level = LevelDataClass.new()
	level.id = level_id
	level.display_name = display_name
	level.chapter_id = chapter_id
	level.level_in_chapter = level_in_chapter
	level.map_id = "test_map"

	level.description = description
	level.recommended_towers = recommended_towers
	level.enemy_types = enemy_types
	level.difficulty_modifiers = {
		"easy": {"dmg_mult": 0.75, "gold": 80, "hp_mult": 0.75},
		"hard": {"dmg_mult": 1.5, "gold": 150, "hp_mult": 1.5},
		"normal": {"dmg_mult": 1.0, "gold": 100, "hp_mult": 1.0},
	}
	level.unlock_requirement = ""
	return level


func is_level_unlocked(level_id: String) -> bool:
	return level_id in unlocked_levels


func is_chapter_unlocked(chapter_id: String) -> bool:
	return chapter_id in unlocked_chapters


func get_level_stars(level_id: String, difficulty: String) -> int:
	if level_id not in completed_levels:
		return 0
	var level_results = completed_levels[level_id]
	return level_results.get(difficulty, 0)


func complete_level(level_id: String, difficulty: String, result) -> void:
	var stars = calculate_stars(result.final_shrine_hp, result.max_shrine_hp)
	var gold_reward = _get_level_data(level_id).difficulty_modifiers[difficulty].gold

	# Check if this is first completion before modifying state
	var is_first_completion = level_id not in completed_levels

	# Only a better band than the saved one for this difficulty is kept
	var earned_more := TalentProgress.record(completed_levels, level_id, difficulty, stars)

	total_gold += gold_reward
	level_completed.emit(level_id, stars, difficulty)
	if earned_more:
		talents_changed.emit()

	# Unlock next level if this is the first win at any difficulty
	if is_first_completion:
		unlock_next_level(level_id)
		# Check if chapter is now complete and unlock next chapter
		var level_data = _get_level_data(level_id)
		if level_data and is_chapter_complete(level_data.chapter_id):
			unlock_next_chapter(level_data.chapter_id)

	save_progression()


## Records a finished campaign battle on `level`: keeps the result for the results screen,
## completes the level on a win and saves. Returns the talent points the win added and
## the next level, if it is open.
func settle_battle(level: LevelData, difficulty: String, result: GameResult) -> Settlement:
	var settlement := Settlement.new()
	last_battle_result = result
	if result.won:
		var before := talent_points_earned()
		complete_level(level.id, difficulty, result)
		settlement.points_gained = talent_points_earned() - before
		settlement.following = next_level(level)
	save_progression()
	return settlement


## Stars and talent points share one scale. A win is worth at least one star.
func calculate_stars(shrine_hp: int, max_hp: int) -> int:
	return maxi(1, TalentProgress.band(shrine_hp, max_hp))


func side() -> String:
	return talents.side


## Picks "light" or "dark" for good. Returns false once a side is set.
func choose_side(new_side: String) -> bool:
	return _talents_changed_if(talents.choose_side(new_side))


func talent_ranks() -> Dictionary:
	return talents.ranks()


func talent_rank(talent_id: String) -> int:
	return talents.rank_of(talent_id)


## Points from the best band of every cleared level. Derived, never saved.
func talent_points_earned() -> int:
	return TalentProgress.earned(completed_levels)


func talent_points_available() -> int:
	return talents.available(talent_points_earned())


func can_buy_talent(talent_id: String, rank: int) -> bool:
	return talents.can_buy(talent_id, rank, talent_points_earned())


## Buys the next rank of a talent. `rank` must be the current rank plus one.
func buy_talent(talent_id: String, rank: int) -> bool:
	return _talents_changed_if(talents.buy(talent_id, rank, talent_points_earned()))


## Refunds every rank for TalentProgress.RESPEC_GOLD_COST gold.
func respec_talents() -> bool:
	if not talents.respec(total_gold):
		return false
	total_gold -= TalentProgress.RESPEC_GOLD_COST
	return _talents_changed_if(true)


## Returns true the first time a story beat is marked.
func mark_story_seen(story_id: String) -> bool:
	if story_id == "" or story_id in story_seen:
		return false
	story_seen.append(story_id)
	save_progression()
	return true


func has_seen_story(story_id: String) -> bool:
	return story_id in story_seen


func unlock_next_level(current_level_id: String) -> void:
	var level_data = _get_level_data(current_level_id)
	if not level_data:
		return

	# Find next level in same chapter
	var chapter = _get_chapter_by_id(level_data.chapter_id)
	if not chapter:
		return

	# Only the level straight after this one (level_in_chapter counts from 0), even if
	# that one is already open
	var following_index: int = level_data.level_in_chapter + 1
	if following_index < chapter.levels.size():
		var next_level = chapter.levels[following_index]
		if next_level.id not in unlocked_levels:
			unlocked_levels.append(next_level.id)
			level_unlocked.emit(next_level.id)


func unlock_next_chapter(current_chapter_id: String) -> void:
	var current_idx = _get_chapter_index(current_chapter_id)
	if current_idx >= 0 and current_idx + 1 < all_chapters.size():
		var next_chapter = all_chapters[current_idx + 1]
		if next_chapter.id not in unlocked_chapters:
			unlocked_chapters.append(next_chapter.id)
			# Unlock first level of next chapter
			if next_chapter.levels.size() > 0:
				var first_level = next_chapter.levels[0]
				if first_level.id not in unlocked_levels:
					unlocked_levels.append(first_level.id)
					level_unlocked.emit(first_level.id)
			chapter_unlocked.emit(next_chapter.id)


func is_chapter_complete(chapter_id: String) -> bool:
	var chapter = _get_chapter_by_id(chapter_id)
	if not chapter:
		return false

	for level in chapter.levels:
		if level.id not in completed_levels:
			return false
	return true


## Everything the save file holds, marked with the save format and version.
func save_data() -> Dictionary:
	var data := {
		"format": SaveTransfer.FORMAT,
		"unlocked_levels": unlocked_levels.duplicate(),
		"completed_levels": completed_levels.duplicate(true),
		"unlocked_chapters": unlocked_chapters.duplicate(),
		"total_gold": total_gold,
		"codex": codex.to_dict(),
		"story_seen": story_seen.duplicate(),
		"version": SaveMigration.VERSION,
	}
	data.merge(talents.to_dict())
	return data


## The current progress as a save code to copy or keep.
func export_save_code() -> String:
	return SaveTransfer.export_code(save_data())


## Replaces all progress with a save code's. The current save is copied to
## save_path + SaveTransfer.BACKUP_SUFFIX first. A code that is refused changes nothing.
func import_save_code(code: String) -> SaveImportResult:
	var result := SaveTransfer.import_code(code)
	if not result.ok():
		return result
	var backup := save_path + SaveTransfer.BACKUP_SUFFIX
	if FileAccess.file_exists(save_path) and DirAccess.copy_absolute(save_path, backup) != OK:
		var failed := SaveImportResult.new()
		failed.problem = SaveTransfer.Problem.BACKUP_FAILED
		return failed
	var before := save_data()
	_apply(result.data)
	if not save_progression():
		# Nothing reached the disk, so keep playing the progress that is stored there
		_apply(before)
		var unsaved := SaveImportResult.new()
		unsaved.problem = SaveTransfer.Problem.SAVE_FAILED
		return unsaved
	load_progression()
	talents_changed.emit()
	return result


## Starts over with the fresh save of a first launch and writes it, so every field the save
## holds is wiped, the side included. Settings are kept: they live in SceneManager's file.
## The current save is copied to save_path + SaveTransfer.BACKUP_SUFFIX first. False, with
## the progress and the file unchanged, when the backup or the fresh save fails.
func reset_progress() -> bool:
	var backup := save_path + SaveTransfer.BACKUP_SUFFIX
	var existed := FileAccess.file_exists(save_path)
	if existed and DirAccess.copy_absolute(save_path, backup) != OK:
		return false
	var before := save_data()
	_apply(SaveMigration.defaults())
	if save_progression():
		talents_changed.emit()
		return true
	# Opening the file for writing empties it, so put the copy back as well
	_apply(before)
	if existed:
		DirAccess.copy_absolute(backup, save_path)
	elif FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	return false


## False when the file could not be written, for example when storage is full.
func save_progression() -> bool:
	var data := save_data()

	# A newer or unreadable file holds data this version cannot write back
	if _backup_before_write == save_path:
		SaveMigration.backup(save_path)
	_backup_before_write = ""

	var file = FileAccess.open(save_path, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return file.get_error() == OK


func load_progression() -> void:
	if not FileAccess.file_exists(save_path):
		return

	var file = FileAccess.open(save_path, FileAccess.READ)
	if not file:
		return

	var json := JSON.new()
	var saved: Variant = json.data if json.parse(file.get_as_text()) == OK else null
	_backup_before_write = save_path if SaveMigration.needs_backup(saved) else ""
	_apply(SaveMigration.migrate(saved))


func _apply(save: Dictionary) -> void:
	var data := SaveMigration.known_fields(save)
	unlocked_levels.assign(data.unlocked_levels)
	completed_levels = data.completed_levels
	unlocked_chapters.assign(data.unlocked_chapters)
	total_gold = data.total_gold
	talents = TalentProgress.from_dict(data)
	story_seen.assign(data.story_seen)
	codex = CodexProgress.from_dict(data.codex)


func _talents_changed_if(changed: bool) -> bool:
	if changed:
		save_progression()
		talents_changed.emit()
	return changed


func _get_level_data(level_id: String):
	for chapter in all_chapters:
		for level in chapter.levels:
			if level.id == level_id:
				return level
	return null


func _get_chapter_by_id(chapter_id: String):
	for chapter in all_chapters:
		if chapter.id == chapter_id:
			return chapter
	return null


func _get_chapter_index(chapter_id: String) -> int:
	for i in range(all_chapters.size()):
		if all_chapters[i].id == chapter_id:
			return i
	return -1


## What a finished campaign battle earned
class Settlement:
	extends RefCounted
	## Talent points the win added: 0 unless it beat the level's best band
	var points_gained := 0
	## The level after this one when the win left it open, else null
	var following: LevelData = null
