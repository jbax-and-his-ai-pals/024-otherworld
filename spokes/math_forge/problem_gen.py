"""Problem generator for the Arithmancy / Math Forge Spoke."""

from __future__ import annotations

import random
from dataclasses import dataclass


@dataclass(frozen=True)
class MathProblem:
    prompt: str
    answer: int
    hint: str
    category: str
    difficulty: int


def generate_problem(
    hook_type: str = "mental_math",
    difficulty: int = 1,
    operations: list[str] | None = None,
    rng: random.Random | None = None,
) -> MathProblem:
    """Generate a single integer-answer math problem scaled to difficulty 1-5."""
    r = rng or random.Random()
    diff = max(1, min(5, int(difficulty)))

    if hook_type == "algebra_forge":
        return _gen_algebra(diff, r)
    if hook_type == "speed_drill":
        return _gen_mental_math(diff, operations, r, category="speed_drill")
    return _gen_mental_math(diff, operations, r, category="mental_math")


def generate_session(
    hook_type: str = "mental_math",
    difficulty: int = 1,
    count: int = 6,
    operations: list[str] | None = None,
    seed: int | None = None,
) -> list[MathProblem]:
    """Generate a deterministic or randomized list of problems for a session."""
    r = random.Random(seed)
    return [
        generate_problem(hook_type=hook_type, difficulty=difficulty, operations=operations, rng=r)
        for _ in range(max(1, int(count)))
    ]


def _gen_mental_math(
    diff: int,
    operations: list[str] | None,
    r: random.Random,
    category: str,
) -> MathProblem:
    allowed = operations or _default_ops_for_difficulty(diff)
    op = r.choice(allowed)

    if diff == 1:
        if op == "+":
            a, b = r.randint(2, 19), r.randint(2, 15)
            return MathProblem(f"{a} + {b} = ?", a + b, "Count up from the larger number.", category, diff)
        a = r.randint(10, 25)
        b = r.randint(2, a - 1)
        return MathProblem(f"{a} - {b} = ?", a - b, "Subtract tens, then ones.", category, diff)

    if diff == 2:
        if op == "+":
            a, b = r.randint(15, 68), r.randint(12, 49)
            return MathProblem(f"{a} + {b} = ?", a + b, "Add tens first, then units.", category, diff)
        if op == "-":
            a = r.randint(35, 95)
            b = r.randint(12, a - 5)
            return MathProblem(f"{a} - {b} = ?", a - b, "Bridge through the nearest ten.", category, diff)
        a, b = r.randint(2, 9), r.randint(2, 9)
        return MathProblem(f"{a} × {b} = ?", a * b, "Use a nearby known times-table fact.", category, diff)

    if diff == 3:
        if op == "+":
            a, b = r.randint(45, 199), r.randint(35, 149)
            return MathProblem(f"{a} + {b} = ?", a + b, "Round one number to a multiple of 10.", category, diff)
        if op == "-":
            a = r.randint(90, 240)
            b = r.randint(25, a - 15)
            return MathProblem(f"{a} - {b} = ?", a - b, "Count up from the smaller number.", category, diff)
        if op == "*":
            a, b = r.randint(4, 12), r.randint(4, 12)
            return MathProblem(f"{a} × {b} = ?", a * b, "Split into (10 × b) plus the rest.", category, diff)
        divisor = r.randint(3, 12)
        quotient = r.randint(3, 12)
        dividend = divisor * quotient
        return MathProblem(f"{dividend} ÷ {divisor} = ?", quotient, f"Think: {divisor} × ? = {dividend}.", category, diff)

    if diff == 4:
        if op == "*":
            a, b = r.randint(12, 29), r.randint(4, 9)
            return MathProblem(f"{a} × {b} = ?", a * b, f"Compute ({a // 10 * 10} × {b}) + ({a % 10} × {b}).", category, diff)
        if op == "/":
            divisor = r.randint(4, 14)
            quotient = r.randint(8, 22)
            dividend = divisor * quotient
            return MathProblem(f"{dividend} ÷ {divisor} = ?", quotient, f"Estimate multiples of {divisor} × 10.", category, diff)
        a, b, c = r.randint(4, 9), r.randint(4, 9), r.randint(5, 25)
        return MathProblem(f"{a} × {b} + {c} = ?", a * b + c, "Multiply first, then add.", category, diff)

    # Difficulty 5
    choice = r.randint(0, 2)
    if choice == 0:
        n = r.randint(11, 22)
        return MathProblem(f"{n}² = ?", n * n, f"Use ({n - 10} + 10)² or {n} × {n}.", category, diff)
    if choice == 1:
        a, b, c = r.randint(12, 24), r.randint(3, 7), r.randint(10, 35)
        return MathProblem(f"({a} + {c}) × {b} = ?", (a + c) * b, "Solve inside parentheses first.", category, diff)
    divisor = r.randint(6, 16)
    quotient = r.randint(12, 28)
    dividend = divisor * quotient
    return MathProblem(f"{dividend} ÷ {divisor} = ?", quotient, f"Break {dividend} into {divisor * 10} + {dividend - divisor * 10}.", category, diff)


def _gen_algebra(diff: int, r: random.Random) -> MathProblem:
    if diff == 1:
        x = r.randint(3, 18)
        b = r.randint(4, 16)
        return MathProblem(f"? + {b} = {x + b}", x, f"Subtract {b} from {x + b}.", "algebra_forge", diff)

    if diff == 2:
        x = r.randint(3, 12)
        a = r.randint(2, 9)
        return MathProblem(f"{a} × ? = {a * x}", x, f"Divide {a * x} by {a}.", "algebra_forge", diff)

    if diff == 3:
        x = r.randint(4, 14)
        a = r.randint(2, 5)
        b = r.randint(3, 15)
        rhs = a * x + b
        return MathProblem(f"{a}×? + {b} = {rhs}", x, f"Subtract {b} first, then divide by {a}.", "algebra_forge", diff)

    if diff == 4:
        x = r.randint(5, 16)
        a = r.randint(3, 8)
        b = r.randint(4, 20)
        rhs = a * x - b
        return MathProblem(f"{a}×? - {b} = {rhs}", x, f"Add {b} to {rhs}, then divide by {a}.", "algebra_forge", diff)

    x = r.randint(6, 18)
    d = r.randint(3, 9)
    b = r.randint(4, 14)
    dividend = x * d
    return MathProblem(f"? ÷ {d} + {b} = {x + b}", dividend, f"Isolate (? ÷ {d}) by subtracting {b}, then multiply by {d}.", "algebra_forge", diff)


def _default_ops_for_difficulty(diff: int) -> list[str]:
    if diff == 1:
        return ["+", "-"]
    if diff == 2:
        return ["+", "-", "*"]
    return ["+", "-", "*", "/"]
