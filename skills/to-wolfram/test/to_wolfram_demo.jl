# Dummy test cases for /to-wolfram.
# Each function is one test. The comment gives the command to try and what Wolfram should return.
# TRAP marks a case where a careless translation goes wrong; the skill must say so in its notes.

f1(x) = sin(x)^2 + cos(x)^2        # /to-wolfram f1 -op simplify                → 1
f2(x) = x^2 * exp(-x)              # /to-wolfram f2 -op integrate               → -E^(-x) (2 + 2 x + x^2)
f3(a, b, x) = a*x^2 + b*x          # /to-wolfram f3 -op solve -var x            → {{x -> 0}, {x -> -b/a}}
                                   #   TRAP: Solve assumes a ≠ 0 without saying so
f4(x) = sqrt(x^2)                  # /to-wolfram f4 -op simplify -assume "x > 0" → x
                                   #   TRAP: with no assumption it stays Sqrt[x^2]; over the reals it is Abs[x]
f5(x, y) = atan(y, x)              # /to-wolfram f5 -op diff -var x             → -y/(x^2 + y^2)
                                   #   TRAP: Julia atan(y, x) is Wolfram ArcTan[x, y] (argument order swaps)
f6(v_0, t) = v_0*t - 9.81*t^2/2    # /to-wolfram f6 -op diff -var t             → v0 - (981 t)/100
                                   #   TRAP: v_0 is not a valid Wolfram name (_ means a pattern);
                                   #         9.81 should become the exact 981/100
