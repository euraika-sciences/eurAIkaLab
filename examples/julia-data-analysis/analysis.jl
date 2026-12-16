# Anscombe's quartet: four small data sets with the same summary statistics
# and very different shapes. Uses only Julia's standard library.
#
# Run in the Julia REPL (from this folder):   include("analysis.jl")

using DelimitedFiles, Statistics, Printf

raw, header = readdlm(joinpath(@__DIR__, "data", "anscombe.csv"), ','; header = true)
sets = string.(raw[:, 1])
xs = Float64.(raw[:, 2])
ys = Float64.(raw[:, 3])

for s in ("I", "II", "III", "IV")
    m = sets .== s
    x, y = xs[m], ys[m]
    b = cov(x, y) / var(x)          # least-squares slope
    a = mean(y) - b * mean(x)       # intercept
    @printf("%-4s mean x %.2f  var x %.2f  mean y %.2f  var y %.3f  r %.3f  fit y = %.2f + %.3f x\n",
            s, mean(x), var(x), mean(y), var(y), cor(x, y), a, b)
end

# One variable pair per set, ready for /plot (for example: /plot y3,x3 -scatter)
x1, y1 = xs[sets .== "I"],   ys[sets .== "I"]
x2, y2 = xs[sets .== "II"],  ys[sets .== "II"]
x3, y3 = xs[sets .== "III"], ys[sets .== "III"]
x4, y4 = xs[sets .== "IV"],  ys[sets .== "IV"]
nothing   # keep include() from echoing the last line
