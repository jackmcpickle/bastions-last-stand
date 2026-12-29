class_name TalentMap
extends Control

## A side's talents as a map. The castle stands in the middle and the two schools lead away
## from it: left and right on a wide screen, up and down on a tall one. Trails light up as
## the player takes the talents along them.

signal picked(talent_id: String)
signal entered

const WIDE_AREA := Rect2(24, 104, 1232, 448)
const TALL_AREA := Rect2(24, 262, 712, 836)
## From the castle to the first stop, from one stop to the next, and between branches
const WIDE_STEPS := Vector3(160, 185, 136)
const TALL_STEPS := Vector3(120, 118, 230)
const CASTLE := 104.0
const DOT := 13.0
const TRAIL := Color("59638c")

var nodes := {}
var schools: Array[String] = []
## talent -> how many stops from the castle (from 0) and which branch (0 is the middle)
var _places := {}
var _tall := false
var _accent: Color
var _castle: Texture2D
var _clock := 0.0


func _init(side: String, accent: Color) -> void:
	name = "Map"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_accent = accent
	_castle = CastleArt.texture(side)
	for school: String in TalentTable.SCHOOLS:
		if TalentTable.SCHOOLS[school] == side:
			schools.append(school)
	for start in TalentTree.following(""):
		if TalentTable.TALENTS[start].school in schools:
			_place(start, 0, [-1.0])
	for id: String in _places:
		var node := TalentNode.new(id, accent)
		node.pressed.connect(picked.emit.bind(id))
		node.focus_entered.connect(picked.emit.bind(id))
		node.entered.connect(entered.emit)
		add_child(node)
		nodes[id] = node
	for school in schools:
		var title := _label(school, 22, accent)
		title.text = school.capitalize()
		_label(school + "_spent", 15, FactionCard.MUTED)
	layout(false)


## Puts a talent halfway between the branches that follow it. `row` holds the next free
## branch and moves on at the end of each path. Returns the talent's branch.
func _place(id: String, stop: int, row: Array) -> float:
	var after := TalentTree.following(id)
	var branch := 0.0
	if after.is_empty():
		branch = row[0]
		row[0] += 1.0
	for next in after:
		branch += _place(next, stop + 1, row) / after.size()
	_places[id] = Vector2(stop, 0.0 if stop == 0 else branch)
	return branch


func layout(tall: bool) -> void:
	_tall = tall
	var area := TALL_AREA if tall else WIDE_AREA
	position = area.position
	size = area.size
	for id: String in nodes:
		nodes[id].position = spot(id) - Vector2.ONE * TalentNode.SIDE / 2
	for i in schools.size():
		var start := spot(_start(schools[i]))
		var box := Rect2(start + Vector2(60, -30), Vector2(236, 28))
		if not tall:
			box.position = Vector2(start.x - 118, 16)
		_fit(get_node(schools[i]), box, tall)
		box.position.y += 32
		_fit(get_node(schools[i] + "_spent"), box, tall)
	queue_redraw()


## The middle of a talent's stop, from the map's corner.
func spot(id: String) -> Vector2:
	var steps := TALL_STEPS if _tall else WIDE_STEPS
	var place: Vector2 = _places[id]
	var way := -1.0 if TalentTable.TALENTS[id].school == schools[0] else 1.0
	var out := way * (steps.x + place.x * steps.y)
	var across := place.y * steps.z
	return _middle() + (Vector2(across, out) if _tall else Vector2(out, across))


func refresh() -> void:
	var ranks := ProgressionManager.talent_ranks()
	for id: String in nodes:
		nodes[id].refresh()
	for school in schools:
		get_node(school + "_spent").text = (
			"%s spent" % TalentText.points(Talents.spent_in_school(ranks, school))
		)
	queue_redraw()


func choose(id: String) -> void:
	for other: String in nodes:
		nodes[other].chosen = other == id
		nodes[other].queue_redraw()


func _process(delta: float) -> void:
	if SceneManager.reduced_motion:
		return
	_clock += delta
	for id: String in nodes:
		nodes[id].advance(delta)
	queue_redraw()


func _middle() -> Vector2:
	# The stops' names hang below them, so the map sits a little high
	return size / 2 - Vector2(0, 8)


func _start(school: String) -> String:
	for id in TalentTree.following(""):
		if TalentTable.TALENTS[id].school == school:
			return id
	return ""


func _label(node_name: String, px: int, color: Color) -> Label:
	var made := TalentRow.label(node_name, Rect2(), px, color)
	add_child(made)
	return made


func _fit(label: Label, box: Rect2, tall: bool) -> void:
	label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_LEFT if tall else HORIZONTAL_ALIGNMENT_CENTER
	)
	label.position = box.position
	label.size = box.size


func _draw() -> void:
	RuneBox.paint(self, Rect2(Vector2.ZERO, size), Color("10142be0"), _accent)
	for id: String in nodes:
		var before := TalentTree.previous(id)
		_draw_trail(_middle() if before == "" else spot(before), id)
	var middle := _middle()
	draw_circle(middle, CASTLE * 0.52, Color(_accent, 0.12))
	draw_texture_rect(
		_castle, Rect2(middle - Vector2.ONE * CASTLE / 2, Vector2.ONE * CASTLE), false
	)


## Dots along a curve that leaves one stop and enters the next going away from the castle.
func _draw_trail(from: Vector2, id: String) -> void:
	var node: TalentNode = nodes[id]
	var to := spot(id)
	var lean := (to - from) * (Vector2.DOWN if _tall else Vector2.RIGHT) / 2
	var count := int(from.distance_to(to) / DOT)
	var color := TRAIL
	if node.lock == TalentTree.Lock.PREVIOUS:
		color = Color(TRAIL, 0.45)
	elif node.rank > 0:
		color = _accent
	for i in range(1, count):
		var along := float(i) / count
		var at := from.bezier_interpolate(from + lean, to - lean, to, along).round()
		var shade := color
		if node.affordable and not SceneManager.reduced_motion:
			var beat := pow(maxf(0, cos((along - _clock * 0.5) * TAU)), 6)
			shade = color.lerp(TalentNode.GOLD, beat)
		draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Color("0a0e22", shade.a))
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), shade)
