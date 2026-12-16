# Toolchain notes for this machine (template)

Optional. Keep only the sections for components you installed, and replace every `<...>` with your own value.

## Julia

- Packages live in the default environment `~/.julia/environments/v<major>.<minor>` unless a project says otherwise.
- The Julia extension loads Revise automatically (setting "Use Revise"); `isdefined(Main, :Revise)` in a fresh REPL confirms it.

## Wolfram (Wolfram Engine, Wolfbook, MathLink.jl)

- The free Wolfram Engine allows a limited number of kernels at once (`$MaxLicenseProcesses`; 2 on the machine this was written on). Wolfbook and MathLink.jl compete for them. Check `{$LicenseProcesses, $MaxLicenseProcesses}` before starting MathLink; if they are equal, stop a Wolfbook kernel first (closing the `.wb` tab is not enough).
- If MathLink.jl fails with `could not load library ""`, its build did not find Wolfram. Set `JULIA_MATHKERNEL` to `<path to WolframKernel.exe>` and `JULIA_MATHLINK` to `<path to ml64i4.dll>`, then `] build MathLink`.

## Translating Julia to Wolfram by hand

Check every hand translation numerically against the Julia original at a few points before trusting it. Known traps:
- `atan(y, x)` is `ArcTan[x, y]` (arguments swap).
- Names with `_` (`v_0`) are invalid in Wolfram; rename and say so.
- Make decimals exact (`9.81` → `981/100`) unless told otherwise; say so.
- `Simplify` treats symbols as complex (`Sqrt[x^2]` does not become `x`); `Solve` assumes generic parameters (e.g. `a ≠ 0`). State these assumptions; use `Reduce` when special cases matter.

## Lean

- One shared Lean library for all work: project root `<LEAN_LIBRARY>` (the folder with `lakefile.toml`). One file per topic or article under `<LEAN_LIBRARY>/<Library>/Articles/`. Do not create Lean projects inside other folders.
- From the library root: `lake build`, or `lake env lean <file>.lean` for one file.
- From any other folder: `lake --dir=<LEAN_LIBRARY> build`, or `lake --dir=<LEAN_LIBRARY> lean <absolute path>.lean`. Exit code 0 with no output means the file checks; errors print with `file:line:column`.
- Toolchain: `<contents of lean-toolchain>`. If it is a release candidate, suspect it first when Lean tools misbehave.
