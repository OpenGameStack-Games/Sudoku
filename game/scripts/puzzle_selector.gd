## Centralized puzzle selector that caches res://data/puzzles.json, avoids
## consecutive base layout repeats per difficulty, and applies random dihedral
## symmetries (mirror flip + clockwise rotation) and bijective 1-9 digit
## permutations to produce unique valid 81-character puzzle strings at runtime.
class_name PuzzleSelector
extends RefCounted

const PUZZLES_PATH: String = "res://data/puzzles.json"
const GRID_SIZE: int = 9
const BOARD_LENGTH: int = 81
const VALID_ROTATIONS: Array[int] = [0, 90, 180, 270]

static var _cached_puzzles: Dictionary = {}
static var _cache_loaded: bool = false
static var _last_indices: Dictionary = {}

## Clears the cached puzzle dataset and per-difficulty selection history.
static func clear_cache() -> void:
	_cached_puzzles.clear()
	_cache_loaded = false
	_last_indices.clear()

## Overrides the cached puzzle dataset (primarily for deterministic unit tests)
## and resets per-difficulty selection history.
static func set_cached_puzzles(dataset: Dictionary) -> void:
	_cached_puzzles = _normalize_dataset(dataset)
	_cache_loaded = true
	_last_indices.clear()

## Returns whether the puzzle dataset is currently loaded in memory.
static func is_cache_loaded() -> bool:
	return _cache_loaded

## Returns the last selected base puzzle index for a difficulty, or -1 if none.
static func get_last_selected_index(difficulty: String) -> int:
	return int(_last_indices.get(difficulty, -1))

## Returns a randomly transformed 81-character puzzle string for the given
## difficulty, avoiding immediate repeats of the base puzzle index whenever
## the difficulty contains 2 or more puzzles. Returns "" if unavailable.
static func get_random_puzzle(difficulty: String) -> String:
	if difficulty == "":
		return ""
	_ensure_cache_loaded()
	if not _cached_puzzles.has(difficulty):
		return ""
	var puzzles_variant: Variant = _cached_puzzles[difficulty]
	if not (puzzles_variant is Array):
		return ""
	var puzzles: Array = puzzles_variant as Array
	if puzzles.is_empty():
		return ""

	var index: int = _pick_base_index(difficulty, puzzles.size())
	var result: String = str(puzzles[index])
	var should_mirror: bool = (randi() % 2) == 1
	if should_mirror:
		result = mirror_puzzle(result)
	var degrees: int = VALID_ROTATIONS[randi() % VALID_ROTATIONS.size()]
	if degrees != 0:
		result = rotate_puzzle(result, degrees)
	result = permute_digits(result, _build_random_digit_map())

	print_debug(
		"PuzzleSelector: Selected '%s' base index %d (mirror=%s, rot=%d)."
		% [difficulty, index, str(should_mirror), degrees]
	)
	return result

## Rotates an 81-character row-major 9x9 grid clockwise by 0, 90, 180, or 270
## degrees. Returns the input unchanged if its length or angle is invalid.
static func rotate_puzzle(puzzle_string: String, degrees: int) -> String:
	if puzzle_string.length() != BOARD_LENGTH:
		push_warning(
			"PuzzleSelector: Cannot rotate puzzle of length %d (expected %d)."
			% [puzzle_string.length(), BOARD_LENGTH]
		)
		return puzzle_string

	var normalized_degrees: int = ((degrees % 360) + 360) % 360
	if normalized_degrees == 0:
		return puzzle_string
	if not VALID_ROTATIONS.has(normalized_degrees):
		push_warning(
			"PuzzleSelector: Unsupported rotation angle %d; expected 0, 90, 180, or 270."
			% degrees
		)
		return puzzle_string

	var chars: PackedStringArray = PackedStringArray()
	chars.resize(BOARD_LENGTH)
	for r: int in range(GRID_SIZE):
		for c: int in range(GRID_SIZE):
			var dest_r: int = r
			var dest_c: int = c
			match normalized_degrees:
				90:
					dest_r = c
					dest_c = (GRID_SIZE - 1) - r
				180:
					dest_r = (GRID_SIZE - 1) - r
					dest_c = (GRID_SIZE - 1) - c
				270:
					dest_r = (GRID_SIZE - 1) - c
					dest_c = r
			chars[dest_r * GRID_SIZE + dest_c] = puzzle_string.substr(r * GRID_SIZE + c, 1)
	return "".join(chars)

## Mirrors an 81-character row-major 9x9 grid horizontally across columns:
## (r, c) -> (r, 8 - c). Returns the input unchanged if its length is invalid.
static func mirror_puzzle(puzzle_string: String) -> String:
	if puzzle_string.length() != BOARD_LENGTH:
		push_warning(
			"PuzzleSelector: Cannot mirror puzzle of length %d (expected %d)."
			% [puzzle_string.length(), BOARD_LENGTH]
		)
		return puzzle_string

	var chars: PackedStringArray = PackedStringArray()
	chars.resize(BOARD_LENGTH)
	for r: int in range(GRID_SIZE):
		for c: int in range(GRID_SIZE):
			var dest_c: int = (GRID_SIZE - 1) - c
			chars[r * GRID_SIZE + dest_c] = puzzle_string.substr(r * GRID_SIZE + c, 1)
	return "".join(chars)

## Remaps digits '1' through '9' in an 81-character puzzle string using
## digit_map while keeping '0' cells unchanged. Returns the input unchanged if
## its length is invalid.
static func permute_digits(puzzle_string: String, digit_map: Dictionary) -> String:
	if puzzle_string.length() != BOARD_LENGTH:
		push_warning(
			"PuzzleSelector: Cannot permute digits for puzzle of length %d (expected %d)."
			% [puzzle_string.length(), BOARD_LENGTH]
		)
		return puzzle_string

	var chars: PackedStringArray = PackedStringArray()
	chars.resize(BOARD_LENGTH)
	for i: int in range(BOARD_LENGTH):
		var ch: String = puzzle_string.substr(i, 1)
		if ch == "0":
			chars[i] = "0"
		elif digit_map.has(ch):
			chars[i] = str(digit_map[ch])
		else:
			chars[i] = ch
	return "".join(chars)

static func _ensure_cache_loaded() -> void:
	if _cache_loaded:
		return
	_cached_puzzles = {}
	_cache_loaded = true

	if not FileAccess.file_exists(PUZZLES_PATH):
		push_warning("PuzzleSelector: Puzzle dataset not found at %s." % PUZZLES_PATH)
		return

	var file: FileAccess = FileAccess.open(PUZZLES_PATH, FileAccess.READ)
	if file == null:
		push_warning("PuzzleSelector: Failed to open puzzle dataset at %s." % PUZZLES_PATH)
		return

	var content: String = file.get_as_text()
	file.close()

	var parser: JSON = JSON.new()
	var err: Error = parser.parse(content)
	if err != OK:
		push_error(
			"PuzzleSelector: Failed to parse %s (line %d): %s."
			% [PUZZLES_PATH, parser.get_error_line(), parser.get_error_message()]
		)
		return

	var data: Variant = parser.get_data()
	if typeof(data) != TYPE_DICTIONARY:
		push_error("PuzzleSelector: Expected root Dictionary in %s." % PUZZLES_PATH)
		return

	_cached_puzzles = _normalize_dataset(data as Dictionary)

static func _normalize_dataset(raw_dict: Dictionary) -> Dictionary:
	var normalized: Dictionary = {}
	for key: Variant in raw_dict.keys():
		var diff_key: String = str(key)
		var raw_list: Variant = raw_dict[key]
		if raw_list is Array:
			var puzzles: Array[String] = []
			for entry: Variant in raw_list as Array:
				if entry is String:
					var puzzle_str: String = entry as String
					if puzzle_str.length() == BOARD_LENGTH:
						puzzles.append(puzzle_str)
					else:
						push_warning(
							"PuzzleSelector: Skipping puzzle in '%s' with invalid length %d."
							% [diff_key, puzzle_str.length()]
						)
			normalized[diff_key] = puzzles
	return normalized

static func _pick_base_index(difficulty: String, count: int) -> int:
	if count <= 0:
		return -1
	if count == 1:
		_last_indices[difficulty] = 0
		return 0

	var last_idx: int = int(_last_indices.get(difficulty, -1))
	var chosen_idx: int = 0
	if last_idx >= 0 and last_idx < count:
		# Sample uniformly from the remaining count - 1 indices to avoid repeats.
		chosen_idx = randi() % (count - 1)
		if chosen_idx >= last_idx:
			chosen_idx += 1
	else:
		chosen_idx = randi() % count
	_last_indices[difficulty] = chosen_idx
	return chosen_idx

static func _build_random_digit_map() -> Dictionary:
	var target_digits: Array[String] = ["1", "2", "3", "4", "5", "6", "7", "8", "9"]
	target_digits.shuffle()
	var digit_map: Dictionary = {}
	for i: int in range(GRID_SIZE):
		digit_map[str(i + 1)] = target_digits[i]
	return digit_map
