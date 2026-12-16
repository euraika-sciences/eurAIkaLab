# Two functions to check symbolically, three ways:
#   Symbolics.jl (below), SymPy (check_sympy.py) and Wolfram (the /to-wolfram skill).
#
# Run in the Julia REPL (from this folder):   include("functions.jl")

sigma(x) = 1 / (1 + exp(-x))          # logistic function
dsigma_claim(x) = sigma(x) * (1 - sigma(x))   # claimed derivative

f2(x) = x^2 * exp(-x)                 # integrand

# ---- Symbolics.jl (needs: ] add Symbolics) --------------------------------
using Symbolics
@variables x
D = Differential(x)

d = expand_derivatives(D(sigma(x)))
println("d/dx sigma = ", d)
diff_minus_claim = simplify(d - dsigma_claim(x))
println("d/dx sigma - claim, simplified: ", diff_minus_claim)

# simplify does not always reduce such a difference to 0, so also compare numerically:
# turn the symbolic derivative into an ordinary Julia function and evaluate it
d_num = build_function(d, x; expression = Val{false})
for x0 in (0.3, 1.7, -2.1)
    @assert isapprox(d_num(x0), dsigma_claim(x0); rtol = 1e-12) "mismatch at x = $x0"
end
println("numeric check passed at x = 0.3, 1.7, -2.1")
