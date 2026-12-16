/-!
# The sum of the first n odd numbers is n²

1 + 3 + 5 + ... + (2n - 1) = n * n

Uses only Lean's core library (no Mathlib), so `lake build` needs no downloads.
Put the cursor inside the proof to see each goal in the Infoview, or open
Paperproof to see the proof as a tree.
-/

/-- The sum of the first `n` odd numbers. -/
def sumOdd : Nat → Nat
  | 0 => 0
  | n + 1 => sumOdd n + (2 * n + 1)

#eval sumOdd 5   -- 25

theorem sumOdd_eq_sq (n : Nat) : sumOdd n = n * n := by
  induction n with
  | zero => rfl
  | succ k ih =>
    -- goal: sumOdd (k + 1) = (k + 1) * (k + 1)
    rw [sumOdd, ih]
    -- goal: k * k + (2 * k + 1) = (k + 1) * (k + 1)
    simp only [Nat.add_mul, Nat.mul_add, Nat.mul_one, Nat.one_mul]
    -- goal: k * k + (2 * k + 1) = k * k + k + (k + 1), up to bracketing;
    -- linear once k * k is treated as a single term, which omega does
    omega
