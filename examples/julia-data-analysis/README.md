# Julia data analysis: Anscombe's quartet

Four data sets of eleven points each, published by F. J. Anscombe in 1973 to show why data should be plotted before it is summarized. All four have nearly the same means, variances, correlation and least-squares line, but they look completely different.

**Uses:** Julia (standard library only). Optional: the `/plot` skill and CairoMakie, or any other plotting language.

## Run it

Open this folder in Antigravity, start the Julia REPL, and run:

```julia
include("analysis.jl")
```

Expected output:

```
I    mean x 9.00  var x 11.00  mean y 7.50  var y 4.127  r 0.816  fit y = 3.00 + 0.500 x
II   mean x 9.00  var x 11.00  mean y 7.50  var y 4.128  r 0.816  fit y = 3.00 + 0.500 x
III  mean x 9.00  var x 11.00  mean y 7.50  var y 4.123  r 0.816  fit y = 3.00 + 0.500 x
IV   mean x 9.00  var x 11.00  mean y 7.50  var y 4.123  r 0.817  fit y = 3.00 + 0.500 x
```

## Then plot it

The script leaves `x1, y1` … `x4, y4` in the REPL. With `analysis.jl` open in the editor, ask the agent:

```
/plot y3,x3 -scatter -name anscombe-III
```

It returns a CairoMakie snippet in the house style to paste into the REPL. Try all four: the numbers above are the same, the pictures are not.

## Data

`data/anscombe.csv` (columns `set`, `x`, `y`). Source: F. J. Anscombe, "Graphs in Statistical Analysis", *The American Statistician* 27(1), 17–21 (1973). The same values ship with R as the built-in `anscombe` data set.
