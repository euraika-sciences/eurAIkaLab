# Symbolic check: three computer algebra systems

Two small results, checked three ways:

1. The logistic function $\sigma(x) = 1/(1+e^{-x})$ has derivative $\sigma'(x) = \sigma(x)\,(1-\sigma(x))$.
2. $\int x^2 e^{-x}\,dx = -(x^2 + 2x + 2)\,e^{-x}$, and $\int_0^\infty x^2 e^{-x}\,dx = 2$.

Each system has different strengths, and where they disagree or one cannot finish, a numeric check at a few points is the referee.

| Tool | File | Needs |
|---|---|---|
| Symbolics.jl | `functions.jl` | Julia, `] add Symbolics` |
| SymPy | `check_sympy.py` | Python, `pip install sympy` |
| Wolfram | `wolfram-check.wb`, or the `/to-wolfram` skill | Wolfram Engine (free licence); Wolfbook, or MathLink.jl |

## SymPy

```
python check_sympy.py
```

Expected output:

```
sigma' - sigma(1 - sigma) = 0
integral of x^2 e^-x dx = (-x**2 - 2*x - 2)*exp(-x)
d/dx(result) - integrand = 0
integral from 0 to oo = 2
```

## Symbolics.jl

In the Julia REPL, from this folder: `include("functions.jl")`. It differentiates `sigma`, subtracts the claimed derivative and simplifies. Symbolics.jl may leave the difference in a form that is zero but not written as `0`; the script then evaluates it at three points, which is the check that counts.

## Wolfram, in a Wolfbook notebook

Open `wolfram-check.wb` (needs the Wolfbook extension and the Wolfram Engine) and choose *Run All*. Expected: `True`, $e^{-x}(-x^2-2x-2)$, `2`, and a plot of $x^2e^{-x}$ peaking at $x = 2$.

## Wolfram, through the `/to-wolfram` skill

With `functions.jl` open and run in the REPL, ask the agent:

```
/to-wolfram sigma -op diff
/to-wolfram f2 -op integrate
```

Each returns a Julia snippet that sends the function to Wolfram through MathLink.jl and ends with a spot check against the Julia function. Paste it into the REPL.
