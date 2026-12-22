"""Generate and validate pre-baked Sudoku puzzle datasets.

Uses bitmask row/column/box candidate tracking and Minimum Remaining Values
(MRV) cell selection to keep uniqueness checking fast across all difficulty
tiers, including low-clue very_hard boards.
"""

from __future__ import annotations

import argparse
import json
import os
import random

ALL_DIGITS_MASK: int = 0x1FF  # Bits 0..8 correspond to digits 1..9.
ROWS: tuple[int, ...] = tuple(idx // 9 for idx in range(81))
COLS: tuple[int, ...] = tuple(idx % 9 for idx in range(81))
BOXES: tuple[int, ...] = tuple((idx // 27) * 3 + (idx % 9) // 3 for idx in range(81))
DIFFICULTY_TARGETS: tuple[tuple[str, int], ...] = (
    ("very_easy", 50),
    ("easy", 40),
    ("medium", 30),
    ("hard", 25),
    ("very_hard", 22),
)


def empty_board() -> list[list[int]]:
    """Return an empty 9x9 Sudoku board filled with zeros."""
    return [[0] * 9 for _ in range(9)]


def is_valid(board: list[list[int]], r: int, c: int, val: int) -> bool:
    """Return True if placing val at (r, c) violates no row, column, or box rule."""
    if val < 1 or val > 9:
        return False
    for i in range(9):
        if board[r][i] == val or board[i][c] == val:
            return False
    br = (r // 3) * 3
    bc = (c // 3) * 3
    for i in range(3):
        for j in range(3):
            if board[br + i][bc + j] == val:
                return False
    return True


def _init_masks(
    board: list[list[int]],
) -> tuple[list[int], list[int], list[int], list[int]] | None:
    """Build row/col/box bitmasks and empty cell indices, or None if invalid."""
    row_masks = [0] * 9
    col_masks = [0] * 9
    box_masks = [0] * 9
    empties: list[int] = []

    for r in range(9):
        row = board[r]
        for c in range(9):
            val = row[c]
            idx = r * 9 + c
            if val == 0:
                empties.append(idx)
                continue
            if val < 1 or val > 9:
                return None
            bit = 1 << (val - 1)
            b = BOXES[idx]
            if (row_masks[r] & bit) or (col_masks[c] & bit) or (box_masks[b] & bit):
                return None
            row_masks[r] |= bit
            col_masks[c] |= bit
            box_masks[b] |= bit

    return row_masks, col_masks, box_masks, empties


def _count_solutions(
    row_masks: list[int],
    col_masks: list[int],
    box_masks: list[int],
    empties: list[int],
    max_count: int = 2,
) -> int:
    """Count Sudoku solutions up to max_count using MRV and bitmask constraints."""
    if max_count <= 0:
        return 0
    num_empties = len(empties)

    def backtrack(pos: int, count: int) -> int:
        if pos == num_empties:
            return count + 1

        best_i = -1
        best_mask = 0
        best_count = 10
        for i in range(pos, num_empties):
            idx = empties[i]
            used = row_masks[ROWS[idx]] | col_masks[COLS[idx]] | box_masks[BOXES[idx]]
            mask = ALL_DIGITS_MASK & ~used
            cand_count = mask.bit_count()
            if cand_count == 0:
                return count
            if cand_count < best_count:
                best_count = cand_count
                best_mask = mask
                best_i = i
                if cand_count == 1:
                    break

        empties[pos], empties[best_i] = empties[best_i], empties[pos]
        idx = empties[pos]
        r = ROWS[idx]
        c = COLS[idx]
        b = BOXES[idx]

        while best_mask:
            bit = best_mask & -best_mask
            best_mask ^= bit
            row_masks[r] |= bit
            col_masks[c] |= bit
            box_masks[b] |= bit
            count = backtrack(pos + 1, count)
            row_masks[r] ^= bit
            col_masks[c] ^= bit
            box_masks[b] ^= bit
            if count >= max_count:
                break

        empties[pos], empties[best_i] = empties[best_i], empties[pos]
        return count

    return backtrack(0, 0)


def solve(board: list[list[int]], count_only: bool = False, max_count: int = 2) -> int:
    """Count valid completions for board up to max_count without mutating board."""
    del count_only  # Retained for backwards compatibility with earlier signature.
    state = _init_masks(board)
    if state is None:
        return 0
    row_masks, col_masks, box_masks, empties = state
    return _count_solutions(row_masks, col_masks, box_masks, empties, max_count=max_count)


def _solve_from_grid(grid: list[int], row_masks: list[int], col_masks: list[int], box_masks: list[int], max_count: int = 2) -> int:
    """Count solutions from precomputed grid and masks without copying the board."""
    empties = [idx for idx in range(81) if grid[idx] == 0]
    return _count_solutions(row_masks, col_masks, box_masks, empties, max_count=max_count)


def generate_full_board() -> list[list[int]]:
    """Generate a random valid completed 9x9 Sudoku board."""
    board = empty_board()
    row_masks = [0] * 9
    col_masks = [0] * 9
    box_masks = [0] * 9
    empties = list(range(81))

    def fill(pos: int) -> bool:
        if pos == 81:
            return True

        best_i = -1
        best_mask = 0
        best_count = 10
        for i in range(pos, 81):
            idx = empties[i]
            used = row_masks[ROWS[idx]] | col_masks[COLS[idx]] | box_masks[BOXES[idx]]
            mask = ALL_DIGITS_MASK & ~used
            cand_count = mask.bit_count()
            if cand_count == 0:
                return False
            if cand_count < best_count:
                best_count = cand_count
                best_mask = mask
                best_i = i
                if cand_count == 1:
                    break

        empties[pos], empties[best_i] = empties[best_i], empties[pos]
        idx = empties[pos]
        r = ROWS[idx]
        c = COLS[idx]
        b = BOXES[idx]

        digits: list[int] = []
        mask = best_mask
        while mask:
            bit = mask & -mask
            mask ^= bit
            digits.append(bit.bit_length())
        random.shuffle(digits)

        for val in digits:
            bit = 1 << (val - 1)
            board[r][c] = val
            row_masks[r] |= bit
            col_masks[c] |= bit
            box_masks[b] |= bit
            if fill(pos + 1):
                return True
            board[r][c] = 0
            row_masks[r] ^= bit
            col_masks[c] ^= bit
            box_masks[b] ^= bit

        empties[pos], empties[best_i] = empties[best_i], empties[pos]
        return False

    fill(0)
    return board


def _board_to_state(board: list[list[int]]) -> tuple[list[int], list[int], list[int], list[int], int]:
    """Convert a valid 9x9 board to flat grid, bitmasks, and clue count."""
    state = _init_masks(board)
    if state is None:
        raise ValueError("Cannot remove cells from an invalid Sudoku board.")
    row_masks, col_masks, box_masks, empties = state
    grid = [board[r][c] for r in range(9) for c in range(9)]
    clues = 81 - len(empties)
    return grid, row_masks, col_masks, box_masks, clues


def _write_grid_to_board(grid: list[int], board: list[list[int]]) -> list[list[int]]:
    """Copy a flat 81-element grid back into the 9x9 board and return it."""
    for idx in range(81):
        board[ROWS[idx]][COLS[idx]] = grid[idx]
    return board


def remove_cells_with_symmetry(board: list[list[int]], target_clues: int) -> list[list[int]]:
    """Remove clues in 180-degree rotationally symmetric pairs while preserving uniqueness."""
    grid, row_masks, col_masks, box_masks, clues = _board_to_state(board)
    pairs = [idx for idx in range(81) if idx <= 80 - idx]
    random.shuffle(pairs)

    for idx in pairs:
        if clues <= target_clues:
            break

        sym_idx = 80 - idx
        v1 = grid[idx]
        v2 = grid[sym_idx]
        if v1 == 0 and v2 == 0:
            continue

        removed = 0
        if v1 != 0:
            bit1 = 1 << (v1 - 1)
            grid[idx] = 0
            row_masks[ROWS[idx]] ^= bit1
            col_masks[COLS[idx]] ^= bit1
            box_masks[BOXES[idx]] ^= bit1
            removed += 1
        if sym_idx != idx and v2 != 0:
            bit2 = 1 << (v2 - 1)
            grid[sym_idx] = 0
            row_masks[ROWS[sym_idx]] ^= bit2
            col_masks[COLS[sym_idx]] ^= bit2
            box_masks[BOXES[sym_idx]] ^= bit2
            removed += 1

        if _solve_from_grid(grid, row_masks, col_masks, box_masks, max_count=2) == 1:
            clues -= removed
        else:
            if v1 != 0:
                bit1 = 1 << (v1 - 1)
                grid[idx] = v1
                row_masks[ROWS[idx]] |= bit1
                col_masks[COLS[idx]] |= bit1
                box_masks[BOXES[idx]] |= bit1
            if sym_idx != idx and v2 != 0:
                bit2 = 1 << (v2 - 1)
                grid[sym_idx] = v2
                row_masks[ROWS[sym_idx]] |= bit2
                col_masks[COLS[sym_idx]] |= bit2
                box_masks[BOXES[sym_idx]] |= bit2

    return _write_grid_to_board(grid, board)


def remove_cells_asymmetrical(board: list[list[int]], target_clues: int) -> list[list[int]]:
    """Remove individual clues while preserving a unique Sudoku solution."""
    grid, row_masks, col_masks, box_masks, clues = _board_to_state(board)
    cells = list(range(81))
    random.shuffle(cells)

    for idx in cells:
        if clues <= target_clues:
            break

        val = grid[idx]
        if val == 0:
            continue

        bit = 1 << (val - 1)
        grid[idx] = 0
        row_masks[ROWS[idx]] ^= bit
        col_masks[COLS[idx]] ^= bit
        box_masks[BOXES[idx]] ^= bit

        if _solve_from_grid(grid, row_masks, col_masks, box_masks, max_count=2) == 1:
            clues -= 1
        else:
            grid[idx] = val
            row_masks[ROWS[idx]] |= bit
            col_masks[COLS[idx]] |= bit
            box_masks[BOXES[idx]] |= bit

    return _write_grid_to_board(grid, board)


def board_to_string(board: list[list[int]]) -> str:
    """Serialize a 9x9 board to an 81-character row-major digit string."""
    return "".join(str(board[r][c]) for r in range(9) for c in range(9))


def generate_puzzles(
    count: int,
    target_clues: int,
    max_attempts: int = 20,
    max_duplicate_retries: int = 100,
) -> list[str]:
    """Generate count unique Sudoku puzzle strings targeting target_clues givens."""
    puzzles: list[str] = []
    seen: set[str] = set()
    duplicate_streak = 0

    while len(puzzles) < count:
        best_board: list[list[int]] | None = None
        best_remaining = 81

        for _attempt in range(max_attempts):
            board = generate_full_board()
            if target_clues >= 30:
                board = remove_cells_with_symmetry(board, target_clues)
            else:
                board = remove_cells_asymmetrical(board, target_clues)

            remaining = sum(1 for r in range(9) for c in range(9) if board[r][c] != 0)
            if remaining <= best_remaining:
                best_remaining = remaining
                best_board = board

            if remaining <= target_clues:
                break

        if best_board is None:
            raise RuntimeError(f"Failed to generate a puzzle for target_clues={target_clues}.")

        puzzle_str = board_to_string(best_board)
        if puzzle_str in seen:
            duplicate_streak += 1
            if duplicate_streak >= max_duplicate_retries:
                raise RuntimeError(
                    f"Exceeded {max_duplicate_retries} consecutive duplicate puzzles for target_clues={target_clues}."
                )
            continue

        duplicate_streak = 0
        if best_remaining > target_clues:
            print(
                f"Could not reach {target_clues} clues after {max_attempts} attempts. "
                f"Accepting {best_remaining} clues."
            )

        seen.add(puzzle_str)
        puzzles.append(puzzle_str)
        print(f"Generated puzzle {len(puzzles)}/{count}")

    return puzzles


def main(argv: list[str] | None = None) -> int:
    """CLI entrypoint for generating the pre-baked Sudoku dataset JSON."""
    parser = argparse.ArgumentParser(description="Generate Sudoku Puzzles")
    parser.add_argument("--count", type=int, default=50, help="Count of puzzles per difficulty")
    parser.add_argument("--out", type=str, default="game/data/puzzles.json", help="Output JSON path")
    args = parser.parse_args(argv)

    dataset: dict[str, list[str]] = {}
    for difficulty, target_clues in DIFFICULTY_TARGETS:
        label = difficulty.replace("_", " ").title()
        print(f"Generating {label} puzzles...")
        dataset[difficulty] = generate_puzzles(args.count, target_clues)

    out_dir = os.path.dirname(args.out)
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(dataset, f, indent=4)
        f.write("\n")
    print(f"Exported dataset to {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
