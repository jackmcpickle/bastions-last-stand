class_name TalentNode
extends Button

## One stop on the talent map. It shows how far the player is: a dim shape while the path
## has not reached it, its defense and the level it waits for once it has, and in full
## color when it can be bought or has ranks.

## Enter was pressed here, so keyboard players can go straight to buying
signal entered

const SIDE := 80.0
const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const MUTED := FactionCard.MUTED
const NAME_WIDTH := 184.0
const FLASH_TIME := 0.7

var talent_id := ""
var accent := GOLD
var rank := 0
var lock := TalentTree.Lock.NONE
var affordable := false
var chosen := false
var clock := 0.0
## Counts down after the path reaches this stop
var flash := 0.0
var _picture: Texture2D
var _caption: Label


func _init(id: String, edge: Color) -> void:
	talent_id = id
	name = id
	accent = edge
	size = Vector2.ONE * SIDE
	pivot_offset = size / 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_picture = picture(id)
	_caption = TalentRow.label(
		"Name", Rect2((SIDE - NAME_WIDTH) / 2, SIDE + 2, NAME_WIDTH, 22), 16, WHITE
	)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_caption)


## The defense a talent is about, or the castle for the rules that help everything.
static func picture(id: String) -> Texture2D:
	var side := Talents.side_of(id)
	if TalentTable.TALENTS[id].get("team_only", false):
		return CastleArt.texture(side)
	var defense := TalentTree.defense(id)
	return DefenseSkin.texture(defense if defense != "" else "archer", side)


## What keeps a talent's first rank shut for the active campaign.
static func lock_of(id: String) -> TalentTree.Lock:
	var level := TalentProgress.reached(ProgressionManager.completed_levels)
	return ProgressionManager.talents.lock(id, level)


func refresh() -> void:
	var before := lock
	rank = ProgressionManager.talent_rank(talent_id)
	lock = lock_of(talent_id)
	affordable = ProgressionManager.can_buy_talent(talent_id, rank + 1)
	if before != TalentTree.Lock.NONE and lock == TalentTree.Lock.NONE and is_inside_tree():
		flash = 0.0 if SceneManager.reduced_motion else FLASH_TIME
	var title: String = TalentTable.TALENTS[talent_id].name
	tooltip_text = title
	_caption.text = title
	_caption.add_theme_color_override("font_color", WHITE if rank > 0 or affordable else MUTED)
	if lock == TalentTree.Lock.PREVIOUS:
		_caption.text = ""  # Not on the player's way yet, so it stays quiet
	elif lock == TalentTree.Lock.DEFENSE:
		_caption.text = "Level %d" % TalentTree.level_for(talent_id)
	queue_redraw()


func advance(delta: float) -> void:
	clock += delta
	flash = maxf(0, flash - delta)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		entered.emit()


func _draw() -> void:
	var middle := size / 2
	var far := lock == TalentTree.Lock.PREVIOUS
	var radius := SIDE / 2 - (8 if far else 2)
	var lit := lock == TalentTree.Lock.NONE and (rank > 0 or affordable)
	var edge := accent if lit else Color("4d567c")
	if affordable and rank == 0:
		var glow := 0.5 if SceneManager.reduced_motion else 0.5 + 0.5 * sin(clock * 3)
		draw_circle(middle, radius + 6, Color(GOLD, 0.12 + 0.16 * glow))
	if flash > 0:
		var gone := 1 - flash / FLASH_TIME
		draw_arc(middle, radius + 34 * gone, 0, TAU, 48, Color(GOLD, 1 - gone), 4, true)
	draw_circle(middle, radius, Color("0a0e22"))
	var face := Color("2b3358") if lit else Color("171c36")
	if rank > 0:
		face = face.lerp(accent, 0.3)
	draw_circle(middle, radius - 3, face)
	draw_arc(middle, radius - 1.5, 0, TAU, 48, edge, 3, true)
	var tint := Color.WHITE
	if far:
		tint = Color(0.25, 0.28, 0.45, 0.8)
	elif not lit:
		tint = Color(0.55, 0.58, 0.72)
	draw_texture_rect(_picture, Rect2(middle - Vector2(24, 28), Vector2(48, 48)), false, tint)
	if not far:
		_draw_pips(middle)
	if chosen or has_focus() or is_hovered():
		var ring := SceneManager.FOCUS_GOLD if has_focus() else WHITE
		draw_arc(middle, SIDE / 2 + 4, 0, TAU, 64, ring if chosen else Color(ring, 0.6), 3, true)


func _draw_pips(middle: Vector2) -> void:
	var top := TalentTable.COSTS.size()
	for i in top:
		var at := middle + Vector2((i - (top - 1) / 2.0) * 11, 27)
		draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color("0a0e22"))
		draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), GOLD if i < rank else Color("4d567c"))
