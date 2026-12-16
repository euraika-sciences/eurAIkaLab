# Spike for /to-wolfram: do the MathLink.jl calls the skill's templates rely on actually work?
# Run in a Julia REPL:   include(raw"<path>\to_wolfram_spike.jl")
# Prints PASS / FAIL / ERROR for each case and a summary. Writes no files.
#
# The code in each case is the "gold" snippet the skill should produce for that demo function.

using MathLink
include(joinpath(@__DIR__, "to_wolfram_demo.jl"))

near(a, b; rtol = 1e-10, atol = 1e-12) = isapprox(a, b; rtol = rtol, atol = atol)
# weval returns plain Julia numbers for numeric results; only Wolfram expressions need evaluating.
wnum(r; kw...) = r isa Number ? r : weval(r; kw...)

const PTS = (0.3, 1.7, -2.1)
const POS = (0.3, 1.7, 2.9)
npass = Ref(0); ntotal = Ref(0)

function case(f, name)
    ntotal[] += 1
    try
        r = f()
        if r === true
            npass[] += 1
            println(rpad(name, 36), "PASS")
        else
            println(rpad(name, 36), "FAIL  ", r)
        end
    catch e
        println(rpad(name, 36), "ERROR ", first(split(sprint(showerror, e), '\n')))
    end
end

case("API: W`...` and weval") do
    weval(W`1 + 1`) == 2 || "got $(weval(W`1 + 1`))"
end

case("API: keyword substitution") do
    v = weval(W`Sin[x]`; x = 0.5)
    near(v, sin(0.5)) || "got $v"
end

case("f1 simplify") do
    res = weval(W`Simplify[Sin[x]^2 + Cos[x]^2]`)
    println("    Wolfram: ", res isa Number ? res : W2Mstr(res))
    all(near(wnum(res; x = p), f1(p)) for p in PTS) || "values differ"
end

case("f2 integrate (check via D)") do
    res = weval(W`Integrate[x^2 Exp[-x], x]`)
    println("    Wolfram: ", W2Mstr(res))
    d = weval(W"D"(res, W"x"))
    all(near(wnum(d; x = p), f2(p)) for p in PTS) || "derivative of result differs from f2"
end

case("f3 solve (roots back into Julia)") do
    sol = weval(W`Solve[a x^2 + b x == 0, x]`)
    println("    Wolfram: ", W2Mstr(sol))
    xs = W2JuliaStruct(weval(W`x /. Solve[a x^2 + b x == 0, x]`; a = 1.3, b = -0.7))
    println("    roots at a=1.3, b=-0.7: ", xs)
    (length(xs) == 2 && all(near(f3(1.3, -0.7, r), 0.0) for r in xs)) || "roots do not zero f3"
end

case("f4 assumption trap") do
    plain = weval(W`Simplify[Sqrt[x^2]]`)
    pos   = weval(W`Simplify[Sqrt[x^2], x > 0]`)
    println("    no assumption: ", W2Mstr(plain), "    x > 0: ", W2Mstr(pos))
    ok_pos  = all(near(wnum(pos; x = p), f4(p)) for p in POS)
    bad_neg = !near(wnum(pos; x = -2.1), f4(-2.1))   # the x > 0 answer must FAIL at a negative point
    (ok_pos && bad_neg) || "ok_pos=$ok_pos, check caught negative point=$bad_neg"
end

case("f5 atan order trap") do
    right = all(near(weval(W`ArcTan[x, y]`; x = p, y = 0.8), f5(p, 0.8)) for p in PTS)
    wrong = all(near(weval(W`ArcTan[y, x]`; x = p, y = 0.8), f5(p, 0.8)) for p in PTS)
    res = weval(W`D[ArcTan[x, y], x]`)
    println("    Wolfram: ", W2Mstr(res))
    h = 1e-6
    dok = all(near(wnum(res; x = p, y = 0.8), (f5(p + h, 0.8) - f5(p - h, 0.8)) / 2h; rtol = 1e-6, atol = 1e-8) for p in PTS)
    (right && !wrong && dok) || "ArcTan[x,y] matches=$right, swapped caught=$(!wrong), derivative ok=$dok"
end

case("f6 underscore + exact constant") do
    res = weval(W`D[v0 t - (981/100) t^2/2, t]`)
    println("    Wolfram: ", W2Mstr(res))
    h = 1e-6
    all(near(wnum(res; v0 = 3.0, t = p), (f6(3.0, p + h) - f6(3.0, p - h)) / 2h; rtol = 1e-6, atol = 1e-8) for p in PTS) ||
        "derivative differs"
end

println("\n$(npass[]) of $(ntotal[]) cases passed")
