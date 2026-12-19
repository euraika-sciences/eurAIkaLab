"""
    WPPlot — Wild Peaches house style for Makie (CairoMakie).

    include("path/to/WPPlot.jl"); using .WPPlot
    fig, ax = wp_figure(:main)
    for (i, (k, lab)) in enumerate([(0.08, "wild type"), (0.05, "low light")])
        y = 2 .* exp.(k .* t)
        lines!(ax, t, y; wp_series(i)...)
        wp_direct_label!(ax, t, y, lab; i)
    end
    ax.xlabel = "Time (h)"; ax.ylabel = L"Area \$A\$ (cm\$^2\$)"
    wp_save(fig, "slime-area"; alt = "...", data = ["data/area.csv"], seed = 1,
            script = @__FILE__)

`wp_save` refuses a figure that breaks the house rules and writes
`<project>/img/<name>.png` (2x) and `<project>/plots/<name>.json`.
Requires CairoMakie. SHA and Dates are standard libraries.
"""
module WPPlot

using CairoMakie
using SHA, Dates, Printf

export wp_theme, wp_use, wp_figure, wp_series, wp_highlight, wp_context, wp_cmap,
       wp_direct_label!, wp_panel_labels!, wp_check, wp_save, WP,
       wp_inbox_start, wp_inbox_stop

include(joinpath(@__DIR__, "wp_style_gen.jl"))

const FONTDIR = let c = [joinpath(@__DIR__, "..", "..", "fonts"), joinpath(@__DIR__, "fonts")]
    i = findfirst(isdir, c); i === nothing ? nothing : c[i]
end

col(h) = parse(Makie.Colors.Colorant, h)

# Tick labels with the fewest decimals (0-8) that show every value exactly.
# Printf writes a plain hyphen for negatives: ET Book has no U+2212 minus sign,
# which Makie's default labels use.
function wp_tickformat(vs)
    isempty(vs) && return String[]
    tol = 1e-9 * max(1.0, maximum(abs, vs))
    k = findfirst(d -> all(v -> isapprox(v, round(v; digits = d); atol = tol), vs), 0:8)
    d = k === nothing ? 8 : k - 1
    fmt = Printf.Format("%.$(d)f")
    [replace(Printf.format(fmt, v), r"^-(0(\.0*)?)$" => s"\1") for v in vs]   # no "-0"
end

function _fonts()
    FONTDIR === nothing && return (; regular = WP.fonts.family[1])
    f(n) = joinpath(FONTDIR, n)
    (; regular = f("et-book-roman-line-figures.ttf"),
       bold = f("et-book-bold-line-figures.ttf"),
       italic = f("et-book-display-italic-old-style-figures.ttf"))
end

function wp_theme()
    p, fs, a, ln = WP.page, WP.fonts.size, WP.axes, WP.lines
    Theme(;
        fontsize = fs.tick,
        fonts = _fonts(),
        backgroundcolor = col(p.background),
        textcolor = col(p.text),
        palette = (; color = col.(WP.palette.categorical), marker = WP_MARKERS,
                   linestyle = WP_DASHES),
        Axis = (;
            backgroundcolor = col(p.background),
            topspinevisible = "top" in a.spines, rightspinevisible = "right" in a.spines,
            leftspinevisible = "left" in a.spines, bottomspinevisible = "bottom" in a.spines,
            spinewidth = a.spine_width,
            xgridvisible = a.grid, ygridvisible = a.grid,
            xgridcolor = col(p.grid), ygridcolor = col(p.grid),
            xminorgridvisible = false, yminorgridvisible = false,
            xtickalign = a.tick_direction == "out" ? 0 : 1,
            ytickalign = a.tick_direction == "out" ? 0 : 1,
            xticksize = a.tick_length, yticksize = a.tick_length,
            xtickwidth = a.tick_width, ytickwidth = a.tick_width,
            xlabelsize = fs.label, ylabelsize = fs.label,
            xticklabelsize = fs.tick, yticklabelsize = fs.tick,
            xticklabelcolor = col(p.muted), yticklabelcolor = col(p.muted),
            xtickformat = wp_tickformat, ytickformat = wp_tickformat,
            xautolimitmargin = (a.margins, a.margins),
            yautolimitmargin = (a.margins, a.margins),
            titlevisible = a.title,
        ),
        Axis3 = (;
            xtickformat = wp_tickformat, ytickformat = wp_tickformat, ztickformat = wp_tickformat,
            xlabelsize = fs.label, ylabelsize = fs.label, zlabelsize = fs.label,
            xticklabelsize = fs.tick, yticklabelsize = fs.tick, zticklabelsize = fs.tick,
            xticklabelcolor = col(p.muted), yticklabelcolor = col(p.muted), zticklabelcolor = col(p.muted),
            titlevisible = a.title,
            protrusions = (60, 30, 30, 30),   # room on the left for the z label
        ),
        Colorbar = (; spinewidth = a.spine_width, ticklabelsize = fs.tick,
                    ticklabelcolor = col(p.muted), labelsize = fs.label,
                    tickformat = wp_tickformat),
        Legend = (; framevisible = WP.legend.frame, labelsize = fs.legend,
                  backgroundcolor = col(p.background)),
        Lines = (; linewidth = ln.width),
        Scatter = (; markersize = 1.5 * ln.marker_size, strokewidth = ln.marker_edge),
        ScatterLines = (; linewidth = ln.width, markersize = 1.5 * ln.marker_size),
        Errorbars = (; whiskerwidth = 2 * ln.errorbar_cap),
        Text = (; fontsize = fs.annotation),
    )
end

wp_use() = set_theme!(wp_theme())

# ------------------------------------------------------------------ inbox for `/plot -run`
# The agent cannot type into your REPL, but it can write a file. While the inbox runs, saving
# code to `plots/_inbox.jl` runs it in Main, with your variables, as if typed at the prompt.
# It checks the file's modification time twice a second (more reliable on Windows than
# file-change events, which miss saves done by writing a temporary file and renaming it).
const _INBOX = Ref{Union{Task, Nothing}}(nothing)

"""
    wp_inbox_start(path = joinpath(pwd(), "plots", "_inbox.jl"))

Run the code in `path` whenever the file changes. Anything written there runs in your
session, so start the inbox only while you want `/plot -run`, and stop it with `wp_inbox_stop()`.
"""
function wp_inbox_start(path::AbstractString = joinpath(pwd(), "plots", "_inbox.jl"))
    wp_inbox_stop()
    path = abspath(path)
    mkpath(dirname(path)); isfile(path) || touch(path)
    _INBOX[] = @async begin
        lastm = mtime(path)
        lastcode, lastrun = "", 0.0
        while true
            sleep(0.5)
            mtime(path) == lastm && continue
            sleep(0.3)                                  # let the write finish
            lastm = mtime(path)                         # after the wait: a save in two steps counts once
            code = read(path, String)
            isempty(strip(code)) && continue
            # Some editors and agents touch the file twice per save; skip a repeat within 2 s.
            (code == lastcode && time() - lastrun < 2.0) && continue
            lastcode, lastrun = code, time()
            try
                include_string(Main, code, path)
                @info "plot inbox: ran $(basename(path))"
            catch e
                @error "plot inbox: the code in $(basename(path)) failed" exception = (e, catch_backtrace())
            end
        end
    end
    @info "plot inbox running: code saved to $path will run in this session. Stop with wp_inbox_stop()."
    path
end

"""Stop the inbox started by `wp_inbox_start`."""
function wp_inbox_stop()
    t = _INBOX[]
    if t !== nothing && !istaskdone(t)
        try schedule(t, InterruptException(); error = true) catch end
    end
    _INBOX[] = nothing
    nothing
end

"""
New figure at a preset size with one Axis (or Axis3 with `three_d = true`).
Panels only when comparison is the point.

For an interactive window (zoom, pan, rotate in 3D), load GLMakie before showing the figure:
`using GLMakie; GLMakie.activate!(inline = false)`. `wp_save` always renders the file with
CairoMakie, so saved figures are the same whichever backend was used to look at them.
"""
function wp_figure(preset::Symbol = :main; axis = true, three_d = false)
    wp_use()
    haskey(WP.sizes, preset) || error("unknown preset $preset; use one of $(keys(WP.sizes))")
    w, h = getfield(WP.sizes, preset)
    fig = Figure(; size = (w, h))
    fig.attributes[:wp_preset] = preset
    fig.attributes[:wp_size] = (w, h)
    axis || return fig
    three_d ? (fig, Axis3(fig[1, 1])) : (fig, Axis(fig[1, 1]))
end

wp_series(i::Integer; marker = false, dash = false) = begin
    k = i - 1
    d = Dict{Symbol, Any}(:color => col(WP.palette.categorical[mod(k, length(WP.palette.categorical)) + 1]))
    marker && (d[:marker] = WP_MARKERS[mod(k, length(WP_MARKERS)) + 1])
    dash && (d[:linestyle] = WP_DASHES[mod(k, length(WP_DASHES)) + 1])
    (; d...)
end
wp_highlight() = (; color = col(WP.palette.highlight))
wp_context() = (; color = col(WP.palette.context), linewidth = 0.6 * WP.lines.width)
wp_cmap(kind::Symbol = :sequential) = cgrad(col.(getfield(WP.colormaps, kind)))

"""Label a line at its last point in its series color (replaces a legend)."""
function wp_direct_label!(ax, xs, ys, label; i = 1, color = nothing)
    c = color === nothing ? wp_series(i).color : color
    text!(ax, last(xs), last(ys); text = label, color = c, align = (:left, :center),
          offset = (6, 0), fontsize = WP.fonts.size.annotation)
end

function wp_panel_labels!(fig, axes; start = 'a')
    for (k, ax) in enumerate(axes)
        Label(fig[fldmod1(k, size(fig.layout)[2])...], "($(start + k - 1))";
              tellwidth = false, tellheight = false, halign = :left, valign = :top,
              fontsize = WP.fonts.size.panel_label, padding = (-30, 0, 0, -20))
    end
end

"""Rule violations for a figure (empty vector = clean)."""
function wp_check(fig)
    probs = String[]
    get(fig.attributes, :wp_preset, nothing) === nothing &&
        push!(probs, "figure not made with wp_figure(preset)")
    ok = Set(lowercase.(vcat(WP.palette.categorical, WP.palette.fill_only,
                             [WP.palette.highlight, WP.palette.context],
                             [WP.page.background, WP.page.text, WP.page.muted, WP.page.grid])))
    for ax in filter(x -> x isa Axis, fig.content)
        isempty(strip(string(ax.xlabel[]))) && push!(probs, "an axis has no x label")
        isempty(strip(string(ax.ylabel[]))) && push!(probs, "an axis has no y label")
        !isempty(strip(string(ax.title[]))) && push!(probs, "title `$(ax.title[])`: put it in the caption")
        for p in ax.scene.plots
            c = try p.color[] catch; nothing end   # plots without a single color are skipped
            c isa Makie.Colors.Colorant || continue
            h = "#" * lowercase(Makie.Colors.hex(Makie.Colors.RGB(c)))
            h in ok || push!(probs, "color $h is not in the palette")
        end
    end
    unique(probs)
end

_esc(s) = replace(string(s), "\\" => "\\\\", "\"" => "\\\"", "\n" => "\\n")
_json(x::Nothing) = "null"
_json(x::Bool) = string(x)
_json(x::Number) = string(x)
_json(x::AbstractString) = "\"" * _esc(x) * "\""
_json(x::Symbol) = _json(string(x))
_json(x::AbstractVector) = "[" * join(_json.(x), ", ") * "]"
_json(x::AbstractDict) = "{\n" * join(["  \"$(_esc(k))\": $(_json(v))" for (k, v) in x], ",\n") * "\n}"

"""Check the figure, then write img/<name>.png and plots/<name>.json."""
function wp_save(fig, name::AbstractString; alt::AbstractString, data = String[],
                 seed = nothing, project = pwd(), script = nothing, note = "",
                 strict = true)
    length(split(alt)) >= 5 || error("alt text is required (a full sentence)")
    probs = wp_check(fig)
    if !isempty(probs)
        msg = "figure breaks house rules:\n  - " * join(probs, "\n  - ")
        strict ? error(msg) : @warn msg
    end
    out = joinpath(project, WP.output.out_dir, "$name.$(WP.output.format)")
    meta = joinpath(project, WP.output.meta_dir, "$name.json")
    mkpath(dirname(out)); mkpath(dirname(meta))
    # backend = CairoMakie: identical files even when GLMakie is the active (interactive) backend
    save(out, fig; backend = CairoMakie, px_per_unit = WP.output.scale)
    ver(m) = try string(pkgversion(m)) catch; "unknown" end
    side = Dict{String, Any}(
        "name" => name, "image" => relpath(out, project), "alt" => alt, "note" => note,
        "preset" => get(fig.attributes, :wp_preset, nothing) |> x -> x === nothing ? nothing : string(x[]),
        "size_css_px" => haskey(fig.attributes, :wp_size) ? collect(fig.attributes[:wp_size][]) : nothing,
        "scale" => WP.output.scale,
        "script" => script === nothing ? (isempty(PROGRAM_FILE) ? nothing : abspath(PROGRAM_FILE)) : abspath(script),
        "data" => [Dict("path" => d, "sha256" => bytes2hex(open(sha256, d))) for d in data],
        "seed" => seed, "style_version" => WP.version,
        "language" => "Julia $(VERSION)",
        "packages" => Dict("CairoMakie" => ver(CairoMakie), "Makie" => ver(Makie)),
        "created" => Dates.format(now(), "yyyy-mm-ddTHH:MM:SS"),
    )
    write(meta, _json(side))
    out
end

end # module
