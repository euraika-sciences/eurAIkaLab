---
name: to-wolfram
description: Write paste-ready Julia code that sends a Julia function or expression to Wolfram through MathLink.jl for symbolic work (simplify, integrate, differentiate, solve), with a numeric spot-check against the Julia original. Code only; never runs it or writes files. Use on /to-wolfram, or when the user asks to do symbolic math on Julia code with Mathematica.
---

# /to-wolfram for Antigravity: code only

Returns one Julia code block the user pastes into their REPL, where the Julia function already exists. **Do not run the code, start a kernel, or create or edit any file.** The reply is the code block plus at most three notes.

The translation from Julia to Wolfram Language is done by hand and is the step most likely to go wrong. Every snippet therefore ends with a **spot check**: the Wolfram result is evaluated at a few fixed points and compared with the Julia function. A passing check shows the translation agrees at those points; it does not prove the result is right everywhere. Say so when it matters.

## Command

```
/to-wolfram <name or expression> -op <op> [-var <v>] [-assume "<cond>"] [-numeric] [-- free text]
```

| Part | Meaning | Example |
|---|---|---|
| `<name>` | A function in the active `.jl` file, or a Julia expression in backticks | `f2`, `` `x^2*exp(-x)` `` |
| `-op simplify` | `Simplify[expr]` | |
| `-op fullsimplify` | `FullSimplify[expr]` (slower, stronger) | |
| `-op integrate` | Indefinite `Integrate[expr, v]` | |
| `-op diff` | `D[expr, v]` | |
| `-op solve` | `Solve[expr == 0, v]` | |
| `-var <v>` | The variable to act on. Default: the function's only argument; ask if there are several | `-var x` |
| `-assume "<cond>"` | Assumption in Wolfram syntax, passed to the operation | `-assume "x > 0"` |
| `-numeric` | Keep decimal constants as floats instead of exact rationals | |
| `-tex` | Also print the result as LaTeX with `wtex` | |
| `-- <text>` | Anything else, in words | `-- also give the result in TeX` |

If the arguments don't parse, the name isn't in the active file, or a choice is ambiguous, say what you understood and ask. Never guess silently.

## Steps

1. **Find the function** in the active file. Use its body exactly. If it calls other user-defined functions, ask whether to inline them.
2. **Translate** with the table below. Record every non-obvious choice for the notes.
3. **Pick spot-check points.** Default `(0.3, 1.7, -2.1)`. If `-assume` restricts the domain, use points inside it (e.g. `(0.3, 1.7, 2.9)` for `x > 0`). Avoid points where the function is undefined, and say which points you avoided. Give any other parameters fixed values such as `1.3`, `-0.7`, `0.8` and state them.
4. **Write the snippet** from the template for the operation.
5. **Reply** with the code block and at most three notes, in this order:
   - Translation choices (renamed variables, swapped arguments, decimals made exact).
   - Assumptions: the ones the user gave, and the ones Wolfram makes silently (see below).
   - Anything the spot check cannot catch for this case.

## Translation table (Julia → Wolfram)

| Julia | Wolfram | Watch out |
|---|---|---|
| `sin cos tan exp sqrt abs` | `Sin Cos Tan Exp Sqrt Abs` | Square brackets: `Sin[x]` |
| `log(x)`, `log(b, x)`, `log10(x)` | `Log[x]`, `Log[b, x]`, `Log[10, x]` | Same argument order |
| `atan(y, x)` | `ArcTan[x, y]` | **Arguments swap** |
| `asin acos atan(x)` | `ArcSin ArcCos ArcTan[x]` | |
| `pi`, `π`, `ℯ`, `im` | `Pi`, `Pi`, `E`, `I` | |
| `x^2`, `a*b`, `a/b` | `x^2`, `a b` or `a*b`, `a/b` | Julia `2x` is `2 x` |
| `9.81` | `981/100` | Make decimals exact unless `-numeric`; note it |
| `v_0`, `t_s` | `v0`, `ts` | `_` is a pattern in Wolfram; rename and note the mapping |
| `mod(a, b)` | `Mod[a, b]` | `rem` has no direct match: ask |
| `besselj(n, x)`, `gamma(x)` | `BesselJ[n, x]`, `Gamma[x]` | SpecialFunctions.jl names |

Anything not in the table: translate only if certain; otherwise ask.

## Assumptions Wolfram makes silently

- `Simplify` without assumptions treats symbols as complex: `Sqrt[x^2]` stays `Sqrt[x^2]`, not `x` or `Abs[x]`.
- `Solve` returns generic solutions: `Solve[a x^2 + b x == 0, x]` assumes `a != 0`. Say which parameter values are excluded; suggest `Reduce` if the special cases matter.
- `Integrate` drops the constant of integration and may assume parameters are generic.

## Templates

Every snippet starts with:

```julia
using MathLink
wnum(r; kw...) = r isa Number ? r : weval(r; kw...)   # numeric results come back as plain numbers
wstr(r) = r isa Number ? string(r) : weval(W"ToString"(r, W"InputForm"))   # readable Wolfram text
```

With `-tex`, also add and use:

```julia
wtex(r) = weval(W"ToString"(W"TeXForm"(r)))   # LaTeX for Wild Peaches articles
```

**simplify / fullsimplify** — compare the result with the function:

```julia
# Julia:   f1(x) = sin(x)^2 + cos(x)^2
# Wolfram: Sin[x]^2 + Cos[x]^2
res = weval(W`Simplify[Sin[x]^2 + Cos[x]^2]`)
println(wstr(res))

for x0 in (0.3, 1.7, -2.1)   # spot check: result equals f1
    @assert isapprox(wnum(res; x = x0), f1(x0); rtol = 1e-10, atol = 1e-12) "mismatch at x = $x0"
end
println("spot check passed")
```

**integrate** — differentiate the result and compare with the function:

```julia
res = weval(W`Integrate[x^2 Exp[-x], x]`)
println(wstr(res))

d = weval(W"D"(res, W"x"))
for x0 in (0.3, 1.7, -2.1)   # spot check: d/dx of result equals f2
    @assert isapprox(wnum(d; x = x0), f2(x0); rtol = 1e-10, atol = 1e-12) "mismatch at x = $x0"
end
println("spot check passed")
```

**diff** — compare with a central difference of the function (looser tolerance, and say so):

```julia
res = weval(W`D[ArcTan[x, y], x]`)
println(wstr(res))

h = 1e-6
for x0 in (0.3, 1.7, -2.1)   # spot check against a finite difference of f5, y fixed at 0.8
    fd = (f5(x0 + h, 0.8) - f5(x0 - h, 0.8)) / 2h
    @assert isapprox(wnum(res; x = x0, y = 0.8), fd; rtol = 1e-6, atol = 1e-8) "mismatch at x = $x0"
end
println("spot check passed")
```

**solve** — solve again with fixed parameter values and put the roots back into the Julia function:

```julia
sol = weval(W`Solve[a x^2 + b x == 0, x]`)
println(wstr(sol))

xs = W2JuliaStruct(weval(W`x /. Solve[a x^2 + b x == 0, x]`; a = 1.3, b = -0.7))
for r in xs   # spot check: each root zeroes f3 at a = 1.3, b = -0.7
    @assert isapprox(f3(1.3, -0.7, r), 0.0; atol = 1e-10) "root $r does not zero f3"
end
println("spot check passed: ", xs)
```

**With `-assume`**: `Simplify[expr, x > 0]`, `Integrate[expr, x, Assumptions -> x > 0]`; for `solve`, add the condition to the equation (`Solve[expr == 0 && x > 0, x]`) and note that Wolfram may then return conditional or real-only results.

## Not supported yet

Definite integrals, limits, series, systems of equations, and matrix expressions. Say so and ask whether to write the Wolfram call by hand without a spot check.
