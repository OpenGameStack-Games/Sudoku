class_name TestPuzzleSelector
extends TestBase

const SAMPLE_PUZZLE_A: String = "035040000040010507860029431396051842401908605758460319573190086902080050000070190"
const SAMPLE_PUZZLE_B: String = "080030401030420709000076038869000004407090805500000692690310000301042050204060080"

func before_each() -> void:
	PuzzleSelector.clear_cache()

func after_each() -> void:
	PuzzleSelector.clear_cache()
	randomize()

func cleanup() -> void:
	PuzzleSelector.clear_cache()

func _make_unique_grid() -> String:
	var chars: PackedStringArray = PackedStringArray()
	chars.resize(81)
	for i: int in range(81):
		# ASCII 33 ('!') through 113 ('q') gives 81 distinct printable characters.
		chars[i] = char(33 + i)
	return "".join(chars)

func _count_clues(puzzle_str: String) -> int:
	var count: int = 0
	for i: int in range(puzzle_str.length()):
		if puzzle_str.substr(i, 1) != "0":
			count += 1
	return count

func _has_only_digits(puzzle_str: String) -> bool:
	for i: int in range(puzzle_str.length()):
		var ch: String = puzzle_str.substr(i, 1)
		if ch < "0" or ch > "9":
			return false
	return true

func _is_valid_sudoku_board(board_str: String) -> bool:
	if board_str.length() != 81 or not _has_only_digits(board_str):
		return false

	for i: int in range(9):
		var row_seen: Dictionary = {}
		var col_seen: Dictionary = {}
		for j: int in range(9):
			var r_char: String = board_str.substr(i * 9 + j, 1)
			if r_char != "0":
				if row_seen.has(r_char):
					return false
				row_seen[r_char] = true

			var c_char: String = board_str.substr(j * 9 + i, 1)
			if c_char != "0":
				if col_seen.has(c_char):
					return false
				col_seen[c_char] = true

	for box_r: int in range(3):
		for box_c: int in range(3):
			var box_seen: Dictionary = {}
			for i: int in range(3):
				for j: int in range(3):
					var r: int = box_r * 3 + i
					var c: int = box_c * 3 + j
					var char_val: String = board_str.substr(r * 9 + c, 1)
					if char_val != "0":
						if box_seen.has(char_val):
							return false
						box_seen[char_val] = true
	return true

func _has_180_rotational_clue_symmetry(board_str: String) -> bool:
	if board_str.length() != 81:
		return false
	for i: int in range(81):
		var c: String = board_str.substr(i, 1)
		var r: int = i / 9
		var col: int = i % 9
		var sym_i: int = (8 - r) * 9 + (8 - col)
		var sym_c: String = board_str.substr(sym_i, 1)
		if (c == "0") != (sym_c == "0"):
			return false
	return true

func test_rotate_puzzle_all_angles() -> void:
	var grid: String = _make_unique_grid()

	var rot0: String = PuzzleSelector.rotate_puzzle(grid, 0)
	var rot90: String = PuzzleSelector.rotate_puzzle(grid, 90)
	var rot180: String = PuzzleSelector.rotate_puzzle(grid, 180)
	var rot270: String = PuzzleSelector.rotate_puzzle(grid, 270)

	assert_eq(rot0, grid, "0-degree rotation should leave grid unchanged")

	for r: int in range(9):
		for c: int in range(9):
			var src: String = grid.substr(r * 9 + c, 1)
			assert_eq(rot90.substr(c * 9 + (8 - r), 1), src, "90-degree rotation coordinate mismatch")
			assert_eq(rot180.substr((8 - r) * 9 + (8 - c), 1), src, "180-degree rotation coordinate mismatch")
			assert_eq(rot270.substr((8 - c) * 9 + r, 1), src, "270-degree rotation coordinate mismatch")

	assert_eq(PuzzleSelector.rotate_puzzle(rot90, 90), rot180, "Two 90-degree rotations should equal 180")
	assert_eq(PuzzleSelector.rotate_puzzle(rot180, 90), rot270, "Three 90-degree rotations should equal 270")
	assert_eq(PuzzleSelector.rotate_puzzle(rot270, 90), grid, "Four 90-degree rotations should return original grid")
	assert_eq(PuzzleSelector.rotate_puzzle(grid, 360), grid, "360-degree rotation should normalize to 0")
	assert_eq(PuzzleSelector.rotate_puzzle(grid, -90), rot270, "-90-degree rotation should normalize to 270")

func test_mirror_puzzle_coordinates() -> void:
	var grid: String = _make_unique_grid()
	var mirrored: String = PuzzleSelector.mirror_puzzle(grid)

	assert_eq(mirrored.length(), 81, "Mirrored grid should remain 81 characters")
	for r: int in range(9):
		for c: int in range(9):
			var src: String = grid.substr(r * 9 + c, 1)
			assert_eq(mirrored.substr(r * 9 + (8 - c), 1), src, "Mirror coordinate mismatch")

	assert_eq(PuzzleSelector.mirror_puzzle(mirrored), grid, "Mirroring twice should restore the original grid")

func test_all_eight_dihedral_symmetries_preserve_validity_and_symmetry() -> void:
	var expected_clues: int = _count_clues(SAMPLE_PUZZLE_A)
	assert_true(_is_valid_sudoku_board(SAMPLE_PUZZLE_A), "Sample puzzle A should be valid")
	assert_true(_has_180_rotational_clue_symmetry(SAMPLE_PUZZLE_A), "Sample puzzle A should be 180-degree symmetric")

	var unique_grid: String = _make_unique_grid()
	var seen_grid_orientations: Dictionary = {}
	var seen_puzzle_orientations: Dictionary = {}
	var angles: Array[int] = [0, 90, 180, 270]

	for do_mirror: bool in [false, true]:
		for deg: int in angles:
			var transformed_grid: String = unique_grid
			var transformed_puzzle: String = SAMPLE_PUZZLE_A
			if do_mirror:
				transformed_grid = PuzzleSelector.mirror_puzzle(transformed_grid)
				transformed_puzzle = PuzzleSelector.mirror_puzzle(transformed_puzzle)
			transformed_grid = PuzzleSelector.rotate_puzzle(transformed_grid, deg)
			transformed_puzzle = PuzzleSelector.rotate_puzzle(transformed_puzzle, deg)

			seen_grid_orientations[transformed_grid] = true
			seen_puzzle_orientations[transformed_puzzle] = true

			var label: String = "mirror=%s rot=%d" % [str(do_mirror), deg]
			assert_eq(transformed_puzzle.length(), 81, "Length should be 81 for " + label)
			assert_eq(_count_clues(transformed_puzzle), expected_clues, "Clue count should match for " + label)
			assert_true(_is_valid_sudoku_board(transformed_puzzle), "Sudoku validity should hold for " + label)
			assert_true(_has_180_rotational_clue_symmetry(transformed_puzzle), "180-degree clue symmetry should hold for " + label)

	assert_eq(seen_grid_orientations.size(), 8, "Dihedral transforms should produce 8 distinct coordinate orientations")
	assert_eq(seen_puzzle_orientations.size(), 8, "Dihedral transforms should produce 8 distinct puzzle layouts")

func test_permute_digits_bijection_and_preserves_zeros() -> void:
	var reverse_map: Dictionary = {
		"0": "7",
		"1": "9",
		"2": "8",
		"3": "7",
		"4": "6",
		"5": "5",
		"6": "4",
		"7": "3",
		"8": "2",
		"9": "1"
	}
	var permuted: String = PuzzleSelector.permute_digits(SAMPLE_PUZZLE_A, reverse_map)

	assert_eq(permuted.length(), 81, "Permuted puzzle should have length 81")
	assert_eq(_count_clues(permuted), _count_clues(SAMPLE_PUZZLE_A), "Clue count should remain unchanged")
	assert_true(_is_valid_sudoku_board(permuted), "Permuted puzzle should remain a valid Sudoku board")
	assert_true(_has_180_rotational_clue_symmetry(permuted), "Permuted puzzle should retain 180-degree clue symmetry")

	for i: int in range(81):
		var orig_ch: String = SAMPLE_PUZZLE_A.substr(i, 1)
		var new_ch: String = permuted.substr(i, 1)
		if orig_ch == "0":
			assert_eq(new_ch, "0", "Zero cells must remain '0' even if '0' appears in digit_map")
		else:
			assert_eq(new_ch, str(reverse_map[orig_ch]), "Clue digit should match bijective map")

	var cycle_map: Dictionary = {
		"1": "2", "2": "3", "3": "4",
		"4": "5", "5": "6", "6": "7",
		"7": "8", "8": "9", "9": "1"
	}
	var cycled: String = PuzzleSelector.permute_digits(SAMPLE_PUZZLE_B, cycle_map)
	var orig_counts: Dictionary = {}
	var cycled_counts: Dictionary = {}
	for i: int in range(81):
		var oc: String = SAMPLE_PUZZLE_B.substr(i, 1)
		var cc: String = cycled.substr(i, 1)
		orig_counts[oc] = int(orig_counts.get(oc, 0)) + 1
		cycled_counts[cc] = int(cycled_counts.get(cc, 0)) + 1
	for d: int in range(1, 10):
		var src_d: String = str(d)
		var dst_d: String = str(cycle_map[src_d])
		assert_eq(int(cycled_counts.get(dst_d, 0)), int(orig_counts.get(src_d, 0)), "Digit frequency should follow bijection")
	assert_true(_is_valid_sudoku_board(cycled), "Cyclically permuted puzzle should remain valid")

func test_get_random_puzzle_no_consecutive_base_repeats() -> void:
	var clues_a: int = _count_clues(SAMPLE_PUZZLE_A)
	var clues_b: int = _count_clues(SAMPLE_PUZZLE_B)
	assert_ne(clues_a, clues_b, "Fixture puzzles should have distinct clue counts to verify base index")
	var expected_clues: Array[int] = [clues_a, clues_b]

	PuzzleSelector.set_cached_puzzles({
		"easy": [SAMPLE_PUZZLE_A, SAMPLE_PUZZLE_B],
		"medium": [SAMPLE_PUZZLE_A]
	})

	var prev_idx: int = -1
	for step: int in range(30):
		var puzzle: String = PuzzleSelector.get_random_puzzle("easy")
		var idx: int = PuzzleSelector.get_last_selected_index("easy")
		assert_eq(puzzle.length(), 81, "Returned puzzle should be 81 characters")
		assert_true(_is_valid_sudoku_board(puzzle), "Returned puzzle should be valid Sudoku")
		assert_true(_has_180_rotational_clue_symmetry(puzzle), "Returned puzzle should preserve 180-degree symmetry")
		assert_true(idx == 0 or idx == 1, "Base index should be within dataset bounds")
		assert_eq(_count_clues(puzzle), expected_clues[idx], "Clue count should match selected base puzzle")
		if prev_idx != -1:
			assert_ne(idx, prev_idx, "Consecutive base puzzle index must not repeat on step " + str(step))
		prev_idx = idx

	var easy_last_before: int = PuzzleSelector.get_last_selected_index("easy")
	var single_puzzle: String = PuzzleSelector.get_random_puzzle("medium")
	assert_eq(single_puzzle.length(), 81, "Single-puzzle difficulty should still return an 81-char board")
	assert_eq(PuzzleSelector.get_last_selected_index("medium"), 0, "Single-puzzle difficulty should select index 0")
	assert_eq(PuzzleSelector.get_last_selected_index("easy"), easy_last_before, "Per-difficulty history should stay independent")

func test_get_random_puzzle_invalid_and_empty_difficulty() -> void:
	assert_eq(PuzzleSelector.get_random_puzzle(""), "", "Empty difficulty should return empty string")
	assert_eq(PuzzleSelector.get_random_puzzle("unknown_tier"), "", "Unknown difficulty should return empty string")

	PuzzleSelector.set_cached_puzzles({"empty_tier": []})
	assert_eq(PuzzleSelector.get_random_puzzle("empty_tier"), "", "Empty puzzle array should return empty string")

func test_cache_loads_real_dataset_and_transforms() -> void:
	assert_false(PuzzleSelector.is_cache_loaded(), "Cache should start unloaded after clear_cache()")

	var first: String = PuzzleSelector.get_random_puzzle("medium")
	assert_true(PuzzleSelector.is_cache_loaded(), "Cache should be loaded after first lookup")
	var first_idx: int = PuzzleSelector.get_last_selected_index("medium")
	assert_gte(first_idx, 0, "First medium selection should record a valid base index")
	assert_eq(first.length(), 81, "First medium puzzle should be 81 characters")
	assert_true(_is_valid_sudoku_board(first), "First medium puzzle should be valid Sudoku")
	assert_true(_has_180_rotational_clue_symmetry(first), "Medium puzzle should preserve 180-degree clue symmetry")

	var second: String = PuzzleSelector.get_random_puzzle("medium")
	var second_idx: int = PuzzleSelector.get_last_selected_index("medium")
	assert_gte(second_idx, 0, "Second medium selection should record a valid base index")
	assert_ne(second_idx, first_idx, "Second consecutive medium base index should differ from the first")
	assert_eq(second.length(), 81, "Second medium puzzle should be 81 characters")
	assert_true(_is_valid_sudoku_board(second), "Second medium puzzle should be valid Sudoku")

	# Confirm get_random_puzzle applies runtime transformations rather than returning the raw string.
	PuzzleSelector.set_cached_puzzles({"very_easy": [SAMPLE_PUZZLE_A]})
	seed(42)
	var saw_transformed: bool = false
	for _i: int in range(5):
		var candidate: String = PuzzleSelector.get_random_puzzle("very_easy")
		assert_true(_is_valid_sudoku_board(candidate), "Transformed candidate should remain valid Sudoku")
		if candidate != SAMPLE_PUZZLE_A:
			saw_transformed = true
	assert_true(saw_transformed, "get_random_puzzle should apply mirror, rotation, or digit permutation")

func test_invalid_inputs_return_unchanged() -> void:
	var short_str: String = "12345"
	assert_eq(PuzzleSelector.rotate_puzzle(short_str, 90), short_str, "Short string should be returned unchanged on rotate")
	assert_eq(PuzzleSelector.mirror_puzzle(short_str), short_str, "Short string should be returned unchanged on mirror")
	assert_eq(PuzzleSelector.permute_digits(short_str, {"1": "2"}), short_str, "Short string should be returned unchanged on permute")
	assert_eq(PuzzleSelector.rotate_puzzle(SAMPLE_PUZZLE_A, 45), SAMPLE_PUZZLE_A, "Unsupported rotation angle should leave puzzle unchanged")
