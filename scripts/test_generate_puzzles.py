#!/usr/bin/env python3
"""Unit tests for tools/generate_puzzles.py and game/data/puzzles.json."""

from __future__ import annotations

import copy
import io
import json
import random
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from tools import generate_puzzles

REPO_ROOT = Path(__file__).resolve().parent.parent
PUZZLES_PATH = REPO_ROOT / "game" / "data" / "puzzles.json"

CLASSIC_PUZZLE = (
    "530070000"
    "600195000"
    "098000060"
    "800060003"
    "400803001"
    "700020006"
    "060000280"
    "000419005"
    "000080079"
)

CLASSIC_SOLUTION = (
    "534678912"
    "672195348"
    "198342567"
    "859761423"
    "426853791"
    "713924856"
    "961537284"
    "287419635"
    "345286179"
)


def _string_to_board(puzzle: str) -> list[list[int]]:
    return [[int(puzzle[r * 9 + c]) for c in range(9)] for r in range(9)]


def _is_valid_partial_board(board: list[list[int]]) -> bool:
    for r in range(9):
        seen_row: set[int] = set()
        seen_col: set[int] = set()
        for c in range(9):
            rv = board[r][c]
            if rv != 0:
                if rv < 1 or rv > 9 or rv in seen_row:
                    return False
                seen_row.add(rv)
            cv = board[c][r]
            if cv != 0:
                if cv < 1 or cv > 9 or cv in seen_col:
                    return False
                seen_col.add(cv)
    for br in range(0, 9, 3):
        for bc in range(0, 9, 3):
            seen_box: set[int] = set()
            for dr in range(3):
                for dc in range(3):
                    val = board[br + dr][bc + dc]
                    if val != 0:
                        if val in seen_box:
                            return False
                        seen_box.add(val)
    return True


def _has_180_symmetry(board: list[list[int]]) -> bool:
    for r in range(9):
        for c in range(9):
            if (board[r][c] == 0) != (board[8 - r][8 - c] == 0):
                return False
    return True


def _count_clues(board: list[list[int]]) -> int:
    return sum(1 for r in range(9) for c in range(9) if board[r][c] != 0)


class GeneratePuzzlesTests(unittest.TestCase):
    def test_solve_unique_puzzle_returns_one_without_mutating_board(self) -> None:
        board = _string_to_board(CLASSIC_PUZZLE)
        original = copy.deepcopy(board)

        self.assertEqual(1, generate_puzzles.solve(board, max_count=2))
        self.assertEqual(original, board)

    def test_solve_completed_valid_board_returns_one(self) -> None:
        board = _string_to_board(CLASSIC_SOLUTION)
        self.assertEqual(1, generate_puzzles.solve(board, max_count=2))

    def test_solve_multiple_solutions_respects_max_count(self) -> None:
        empty = generate_puzzles.empty_board()
        self.assertEqual(2, generate_puzzles.solve(empty, max_count=2))
        self.assertEqual(3, generate_puzzles.solve(empty, max_count=3))
        self.assertEqual(0, generate_puzzles.solve(empty, max_count=0))

    def test_solve_invalid_and_unsolvable_boards_return_zero(self) -> None:
        duplicate_row = _string_to_board(CLASSIC_PUZZLE)
        duplicate_row[0][2] = 5
        self.assertEqual(0, generate_puzzles.solve(duplicate_row, max_count=2))

        contradiction = _string_to_board(CLASSIC_PUZZLE)
        # Row 0 already contains 5, 3, 7; force cell (0, 2) to 1 while col 2 has 8, etc.,
        # and block all digits for cell (0, 2) by filling box 0/row 0/col 2 with remaining digits.
        contradiction[0][3] = 1
        contradiction[0][5] = 2
        contradiction[0][6] = 4
        contradiction[0][7] = 6
        contradiction[0][8] = 9
        self.assertEqual(0, generate_puzzles.solve(contradiction, max_count=2))

    def test_is_valid_checks_constraints_and_bounds(self) -> None:
        board = _string_to_board(CLASSIC_PUZZLE)
        self.assertTrue(generate_puzzles.is_valid(board, 0, 2, 4))
        self.assertFalse(generate_puzzles.is_valid(board, 0, 2, 5))  # Row conflict
        self.assertFalse(generate_puzzles.is_valid(board, 0, 2, 8))  # Column conflict
        self.assertFalse(generate_puzzles.is_valid(board, 0, 2, 9))  # Box conflict
        self.assertFalse(generate_puzzles.is_valid(board, 0, 2, 0))
        self.assertFalse(generate_puzzles.is_valid(board, 0, 2, 10))

    def test_generate_full_board_produces_valid_complete_solution(self) -> None:
        random.seed(163)
        board = generate_puzzles.generate_full_board()
        self.assertEqual(81, _count_clues(board))
        self.assertTrue(_is_valid_partial_board(board))

    def test_remove_cells_with_symmetry_preserves_symmetry_and_uniqueness(self) -> None:
        random.seed(163)
        full_board = generate_puzzles.generate_full_board()
        puzzle = generate_puzzles.remove_cells_with_symmetry(full_board, 30)

        self.assertTrue(_is_valid_partial_board(puzzle))
        self.assertTrue(_has_180_symmetry(puzzle))
        self.assertLessEqual(_count_clues(puzzle), 35)
        self.assertEqual(1, generate_puzzles.solve(puzzle, max_count=2))

    def test_remove_cells_asymmetrical_preserves_uniqueness(self) -> None:
        random.seed(163)
        full_board = generate_puzzles.generate_full_board()
        puzzle = generate_puzzles.remove_cells_asymmetrical(full_board, 25)

        self.assertTrue(_is_valid_partial_board(puzzle))
        self.assertLessEqual(_count_clues(puzzle), 30)
        self.assertEqual(1, generate_puzzles.solve(puzzle, max_count=2))

    def test_generate_puzzles_deduplicates_within_tier(self) -> None:
        board_a = _string_to_board(CLASSIC_PUZZLE)
        board_b = _string_to_board(CLASSIC_SOLUTION)
        board_b[0][0] = 0
        board_b[8][8] = 0

        str_a = generate_puzzles.board_to_string(board_a)
        str_b = generate_puzzles.board_to_string(board_b)

        with patch.object(
            generate_puzzles,
            "generate_full_board",
            side_effect=[copy.deepcopy(board_a), copy.deepcopy(board_a), copy.deepcopy(board_b)],
        ), patch.object(
            generate_puzzles,
            "remove_cells_with_symmetry",
            side_effect=lambda b, _target: b,
        ), redirect_stdout(io.StringIO()):
            result = generate_puzzles.generate_puzzles(2, 50, max_attempts=1)

        self.assertEqual([str_a, str_b], result)

    def test_generate_puzzles_raises_on_repeated_duplicates(self) -> None:
        board_a = _string_to_board(CLASSIC_PUZZLE)
        with patch.object(
            generate_puzzles,
            "generate_full_board",
            side_effect=lambda: copy.deepcopy(board_a),
        ), patch.object(
            generate_puzzles,
            "remove_cells_with_symmetry",
            side_effect=lambda b, _target: b,
        ), redirect_stdout(io.StringIO()):
            with self.assertRaises(RuntimeError):
                generate_puzzles.generate_puzzles(2, 50, max_attempts=1, max_duplicate_retries=3)

    def test_main_defaults_to_50_puzzles_per_tier_and_writes_utf8_no_bom(self) -> None:
        with TemporaryDirectory() as tmpdir:
            out_path = Path(tmpdir) / "puzzles.json"
            with patch.object(
                generate_puzzles,
                "generate_puzzles",
                side_effect=lambda count, target: [f"{target}:{i}" for i in range(count)],
            ) as mock_gen, redirect_stdout(io.StringIO()):
                exit_code = generate_puzzles.main(["--out", str(out_path)])

            self.assertEqual(0, exit_code)
            self.assertEqual(
                [(50, target) for _name, target in generate_puzzles.DIFFICULTY_TARGETS],
                [call.args for call in mock_gen.call_args_list],
            )
            raw = out_path.read_bytes()
            self.assertFalse(raw.startswith(b"\xef\xbb\xbf"))
            data = json.loads(raw.decode("utf-8"))
            self.assertEqual(
                [name for name, _target in generate_puzzles.DIFFICULTY_TARGETS],
                list(data.keys()),
            )
            for name, _target in generate_puzzles.DIFFICULTY_TARGETS:
                self.assertEqual(50, len(data[name]))

    def test_prebaked_dataset_integrity_and_unique_solvability(self) -> None:
        raw = PUZZLES_PATH.read_bytes()
        self.assertFalse(raw.startswith(b"\xef\xbb\xbf"), "puzzles.json must not have a UTF-8 BOM")
        dataset = json.loads(raw.decode("utf-8"))

        for difficulty, target_clues in generate_puzzles.DIFFICULTY_TARGETS:
            self.assertIn(difficulty, dataset)
            tier = dataset[difficulty]
            self.assertIsInstance(tier, list)
            self.assertGreaterEqual(len(tier), 50, f"{difficulty} must have at least 50 puzzles")
            self.assertEqual(len(tier), len(set(tier)), f"{difficulty} contains duplicate puzzles")

            for puzzle_str in tier:
                self.assertEqual(81, len(puzzle_str))
                self.assertTrue(all(ch in "0123456789" for ch in puzzle_str))
                board = _string_to_board(puzzle_str)
                self.assertTrue(_is_valid_partial_board(board))
                if target_clues >= 30:
                    self.assertTrue(_has_180_symmetry(board), f"{difficulty} puzzle must be 180-degree symmetric")
                self.assertLessEqual(_count_clues(board), target_clues + 5)
                self.assertEqual(
                    1,
                    generate_puzzles.solve(board, max_count=2),
                    f"{difficulty} puzzle is not uniquely solvable: {puzzle_str}",
                )


if __name__ == "__main__":
    unittest.main()
