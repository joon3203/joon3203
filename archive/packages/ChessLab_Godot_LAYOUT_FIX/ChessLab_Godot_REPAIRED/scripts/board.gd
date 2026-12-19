class_name ChessBoard
extends Control

signal square_pressed(square: int)

var state: Dictionary = {}
var selected := -1
var destinations: Array[int] = []
var last_move: Dictionary = {}
var flipped := false
var show_suggestion := false
var suggestion: Dictionary = {}
var _textures := {}
var _tile_size := 0.0
var _board_origin := Vector2.ZERO
var _board_length := 0.0

const LIGHT = Color("e5ebd7")
const DARK = Color("87ad98")
const SELECTED = Color("f1cb6a")
const MOVE_TINT = Color("cbdc73")
const RING = Color("2e6958")
const INK = Color("253b38")

func _ready() -> void:
	custom_minimum_size = Vector2(500, 500)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for side in ["w", "b"]:
		for kind in ["K", "Q", "R", "B", "N", "P"]:
			var name: String = str(side) + str(kind)
			_textures[name] = load("res://assets/pieces/%s.png" % name)

func configure(next_state: Dictionary, next_selected: int = -1, next_targets: Array[int] = [], next_move: Dictionary = {}) -> void:
	state = next_state
	selected = next_selected
	destinations = next_targets
	last_move = next_move
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT or not click.pressed:
		return
	if _tile_size <= 0:
		return
	var p: Vector2 = click.position - _board_origin
	if p.x < 0 or p.y < 0 or p.x >= _board_length or p.y >= _board_length:
		return
	var cx := int(p.x / _tile_size)
	var cy := int(p.y / _tile_size)
	if flipped:
		cx = 7 - cx
		cy = 7 - cy
	square_pressed.emit(cy * 8 + cx)

func _draw() -> void:
	var usable: float = minf(size.x - 18.0, size.y - 18.0)
	_board_length = max(0.0, usable)
	_tile_size = _board_length / 8.0
	_board_origin = (size - Vector2.ONE * _board_length) / 2.0
	if state.is_empty():
		return
	var board: Array = state["b"]
	var face: Font = ThemeDB.fallback_font
	for screen_y in range(8):
		for screen_x in range(8):
			var x := 7 - screen_x if flipped else screen_x
			var y := 7 - screen_y if flipped else screen_y
			var idx := y * 8 + x
			var rect := Rect2(_board_origin + Vector2(screen_x, screen_y) * _tile_size, Vector2.ONE * _tile_size)
			var bg: Color = LIGHT if (x + y) % 2 == 0 else DARK
			draw_rect(rect, bg)
			if idx == selected:
				draw_rect(rect, Color(SELECTED, 0.80))
			elif not last_move.is_empty() and (idx == last_move["from"] or idx == last_move["to"]):
				draw_rect(rect, Color(MOVE_TINT, 0.48))
			if not suggestion.is_empty() and show_suggestion and (idx == suggestion["from"] or idx == suggestion["to"]):
				draw_rect(rect, Color("61b6d7", 0.34))
			var piece: String = board[idx]
			if piece != ".":
				var key := ("w" if ChessRules.white_piece(piece) else "b") + piece.to_upper()
				if _textures.has(key):
					var pad := _tile_size * 0.048
					var dest := Rect2(rect.position + Vector2.ONE * pad, rect.size - Vector2.ONE * (2.0 * pad))
					draw_texture_rect(_textures[key], dest, false)
			if destinations.has(idx):
				if piece == ".":
					draw_circle(rect.get_center(), _tile_size * 0.125, Color(RING, 0.48), true)
				else:
					draw_arc(rect.get_center(), _tile_size * 0.42, 0.0, TAU, 52, Color(RING, 0.75), max(3.0, _tile_size * 0.065), true)
			if screen_x == 0:
				var rank := str(8 - y)
				draw_string(face, rect.position + Vector2(5, 15), rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK, 0.7))
			if screen_y == 7:
				var file := ChessRules.FILES.substr(x, 1)
				draw_string(face, rect.position + Vector2(_tile_size - 13, _tile_size - 5), file, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK, 0.7))
