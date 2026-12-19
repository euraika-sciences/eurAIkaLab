# eurAIkaLab /plot: add these lines to your Julia startup file,
#   ~/.julia/config/startup.jl   (on Windows: C:\Users\<you>\.julia\config\startup.jl)
# Keep anything already in that file (for example `using Revise`).
#
# `plotlab()` loads the house plotting style and starts the inbox that `/plot ... -run` writes to,
# in one command. Defining it costs nothing at startup: Makie is loaded only when you call it.

"""
    plotlab(dir = pwd())

Load the /plot house style and start the `-run` inbox at `dir/plots/_inbox.jl`.
Call it once per Julia session, from your project folder (or pass the folder).
"""
function plotlab(dir::AbstractString = pwd())
    style = joinpath(homedir(), ".gemini", "config", "skills", "plot", "adapters", "julia", "WPPlot.jl")
    isfile(style) || error("plot skill not found at $style")
    inbox = joinpath(dir, "plots", "_inbox.jl")
    # :toplevel runs each step in turn, as if typed at the prompt, so names defined by one
    # step are visible to the next (Julia 1.12 warns about world age otherwise).
    Core.eval(Main, Expr(:toplevel,
        :(isdefined(Main, :WPPlot) || include($style)),
        :(using .WPPlot, CairoMakie),
        :(wp_inbox_start($inbox))))
end

# To start it automatically in every REPL instead, uncomment the next line.
# It adds the time to load CairoMakie (a few seconds) to every Julia start, and the inbox
# will run whatever is saved to plots/_inbox.jl in that folder, so only do this if you
# plot in most sessions.
# atreplinit(_ -> plotlab())
