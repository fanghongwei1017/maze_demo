extends Control
class_name MiniMap3D

const CELL_SIZE := 6.0

var maze_data = []
var maze_w = 0
var maze_h = 0
var player_cell = Vector2i(1, 1)
var treasure_cell = Vector2i(1, 1)
var exit_cell = Vector2i(1, 1)
var has_treasure = false
var shift_open = []
var shift_close = []
var guard_cells = []


func _ready():
	custom_minimum_size = Vector2(200, 200)
	size = custom_minimum_size


func update_maze(p_maze, p_w, p_h):
	maze_data = p_maze
	maze_w = p_w
	maze_h = p_h
	custom_minimum_size = Vector2(maze_w * CELL_SIZE + 20, maze_h * CELL_SIZE + 20)
	size = custom_minimum_size
	queue_redraw()


func _draw():
	if maze_data.size() == 0:
		return

	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.05, 0.06, 0.09, 0.9), true)
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.3, 0.8, 1.0, 0.5), false, 2)

	for y in range(maze_h):
		for x in range(maze_w):
			var rect = Rect2(10 + x * CELL_SIZE, 10 + y * CELL_SIZE, CELL_SIZE, CELL_SIZE)
			if maze_data[y][x]:
				draw_rect(rect, Color(0.4, 0.45, 0.5, 0.9), true)
			else:
				draw_rect(rect, Color(0.15, 0.18, 0.22, 0.9), true)

	for c in shift_close:
		var rect = Rect2(10 + c.x * CELL_SIZE + 1, 10 + c.y * CELL_SIZE + 1, CELL_SIZE - 2, CELL_SIZE - 2)
		draw_rect(rect, Color(0.95, 0.45, 0.15, 0.8), false, 2)

	for c in shift_open:
		var rect = Rect2(10 + c.x * CELL_SIZE + 1, 10 + c.y * CELL_SIZE + 1, CELL_SIZE - 2, CELL_SIZE - 2)
		draw_rect(rect, Color(0.25, 0.85, 0.45, 0.8), false, 2)

	var exit_rect = Rect2(10 + exit_cell.x * CELL_SIZE + 1, 10 + exit_cell.y * CELL_SIZE + 1, CELL_SIZE - 2, CELL_SIZE - 2)
	draw_rect(exit_rect, Color(0.2, 0.95, 0.55, 0.9), true)

	if not has_treasure:
		var treasure_center = Vector2(10 + treasure_cell.x * CELL_SIZE + CELL_SIZE / 2, 10 + treasure_cell.y * CELL_SIZE + CELL_SIZE / 2)
		draw_circle(treasure_center, CELL_SIZE * 0.4, Color(1.0, 0.75, 0.2))

	# guards - red dots
	for gc in guard_cells:
		var gcenter = Vector2(10 + gc.x * CELL_SIZE + CELL_SIZE / 2, 10 + gc.y * CELL_SIZE + CELL_SIZE / 2)
		draw_circle(gcenter, CELL_SIZE * 0.35, Color(1.0, 0.25, 0.2))

	var player_center = Vector2(10 + player_cell.x * CELL_SIZE + CELL_SIZE / 2, 10 + player_cell.y * CELL_SIZE + CELL_SIZE / 2)
	draw_circle(player_center, CELL_SIZE * 0.45, Color(0.2, 0.7, 1.0))
	draw_circle(player_center, CELL_SIZE * 0.45, Color(0.4, 0.85, 1.0), false, 2)
