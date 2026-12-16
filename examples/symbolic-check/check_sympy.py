"""Symbolic checks with SymPy (free). Run: python check_sympy.py"""
import sympy as sp

x = sp.symbols("x", real=True)

# 1. The logistic function and the claim sigma'(x) = sigma(x) * (1 - sigma(x))
sigma = 1 / (1 + sp.exp(-x))
diff_minus_claim = sp.simplify(sp.diff(sigma, x) - sigma * (1 - sigma))
print("sigma' - sigma(1 - sigma) =", diff_minus_claim)          # expect 0

# 2. An integral: antiderivative of x^2 e^(-x), checked by differentiating back
f2 = x**2 * sp.exp(-x)
F2 = sp.integrate(f2, x)
print("integral of x^2 e^-x dx =", F2)
print("d/dx(result) - integrand =", sp.simplify(sp.diff(F2, x) - f2))  # expect 0

# 3. The definite integral over [0, oo): Gamma(3) = 2! = 2
print("integral from 0 to oo =", sp.integrate(f2, (x, 0, sp.oo)))     # expect 2
