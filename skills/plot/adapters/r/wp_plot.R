# wp_plot.R — Wild Peaches house style for ggplot2.
#
#   source("path/to/wp_plot.R")
#   p <- ggplot(df, aes(t, area, colour = condition)) +
#     geom_line() +
#     wp_direct_labels(df, t, area, condition) +
#     scale_colour_wp() +
#     labs(x = "Time (h)", y = expression(Area~A~(cm^2))) +
#     theme_wp()
#   wp_save(p, "slime-area", alt = "...", data = "data/area.csv", seed = 1)
#
# wp_save refuses a plot that breaks the house rules and writes
# <project>/img/<name>.png (2x) and <project>/plots/<name>.json.
# Needs ggplot2. Uses ragg for rendering if installed (recommended: it finds
# system fonts such as ETBembo reliably on Windows), else grDevices::png.

suppressPackageStartupMessages(library(ggplot2))

# Folder of this file, even when it is sourced from inside another sourced file.
.wp_dir <- local({
  files <- vapply(sys.frames(), function(f) if (is.null(f$ofile)) "" else f$ofile, "")
  hit <- rev(files[grepl("wp_plot\\.R$", files)])
  if (length(hit)) dirname(normalizePath(hit[1])) else getwd()
})
source(file.path(.wp_dir, "wp_style_gen.R"))

.wp_family <- function() {
  fams <- WP$fonts$family
  have <- tryCatch(systemfonts::system_fonts()$family, error = function(e) character())
  hit <- fams[fams %in% have]
  if (length(hit)) hit[1] else "serif"
}

# ggplot2 linewidth is in mm; the style is in px = pt at 72 dpi.
.mm <- function(px) px / ggplot2::.pt

theme_wp <- function() {
  p <- WP$page; fs <- WP$fonts$size; a <- WP$axes
  theme_classic(base_size = fs$tick, base_family = .wp_family()) +
    theme(
      plot.background  = element_rect(fill = p$background, colour = NA),
      panel.background = element_rect(fill = p$background, colour = NA),
      legend.background = element_rect(fill = p$background, colour = NA),
      legend.key = element_rect(fill = p$background, colour = NA),
      text = element_text(colour = p$text),
      axis.title = element_text(size = fs$label, colour = p$text),
      axis.text = element_text(size = fs$tick, colour = p$muted),
      axis.line = element_line(colour = p$text, linewidth = .mm(a$spine_width)),
      axis.ticks = element_line(colour = p$text, linewidth = .mm(a$tick_width)),
      axis.ticks.length = unit(if (a$tick_direction == "out") a$tick_length else -a$tick_length, "pt"),
      panel.grid.major = if (isTRUE(a$grid)) element_line(colour = p$grid) else element_blank(),
      panel.grid.minor = element_blank(),
      legend.text = element_text(size = fs$legend),
      legend.title = element_blank(),
      plot.title = element_blank(), plot.subtitle = element_blank(),
      strip.background = element_blank(),
      strip.text = element_text(size = fs$panel_label, hjust = 0)
    )
}

wp_use <- function() {
  # On-screen previews (print(p)) use the default device, which must know the
  # font by name. ragg/httpgd/Positron devices find system fonts on their own.
  fam <- .wp_family()
  if (.Platform$OS.type == "windows" && fam != "serif") {
    args <- list(grDevices::windowsFont(fam)); names(args) <- fam
    do.call(grDevices::windowsFonts, args)
  }
  theme_set(theme_wp())
  update_geom_defaults("line", list(linewidth = .mm(WP$lines$width)))
  update_geom_defaults("path", list(linewidth = .mm(WP$lines$width)))
  update_geom_defaults("point", list(size = .mm(WP$lines$marker_size), stroke = WP$lines$marker_edge))
  invisible(TRUE)
}

scale_colour_wp <- function(...) scale_colour_manual(values = WP$palette$categorical, ...)
scale_fill_wp   <- function(...) scale_fill_manual(values = WP$palette$categorical, ...)
scale_shape_wp  <- function(...) scale_shape_manual(values = WP_SHAPES, ...)
scale_linetype_wp <- function(...) scale_linetype_manual(values = WP_LINETYPES, ...)
scale_colour_wp_c <- function(kind = "sequential", ...) scale_colour_gradientn(colours = WP$colormaps[[kind]], ...)
scale_fill_wp_c   <- function(kind = "sequential", ...) scale_fill_gradientn(colours = WP$colormaps[[kind]], ...)
wp_highlight <- function() WP$palette$highlight
wp_context   <- function() WP$palette$context

# Label each group at its last x value, in its colour; drops the legend.
wp_direct_labels <- function(df, x, y, group, nudge = 0.01) {
  x <- rlang::enquo(x); y <- rlang::enquo(y); g <- rlang::enquo(group)
  last <- do.call(rbind, lapply(split(df, rlang::eval_tidy(g, df)), function(d) {
    d[which.max(rlang::eval_tidy(x, d)), , drop = FALSE]
  }))
  xr <- diff(range(rlang::eval_tidy(x, df)))
  list(
    geom_text(data = last, aes(x = !!x + nudge * xr, y = !!y, label = !!g, colour = !!g),
              hjust = 0, size = WP$fonts$size$annotation / ggplot2::.pt, family = .wp_family()),
    coord_cartesian(clip = "off"),
    theme(legend.position = "none", plot.margin = margin(5.5, 60, 5.5, 5.5))
  )
}

# Rule violations (empty = clean).
wp_check <- function(p) {
  probs <- character()
  b <- ggplot_build(p)
  labs <- p$labels
  if (is.null(labs$x) || !nzchar(paste(deparse(labs$x), collapse = ""))) probs <- c(probs, "no x label")
  if (is.null(labs$y) || !nzchar(paste(deparse(labs$y), collapse = ""))) probs <- c(probs, "no y label")
  if (!is.null(labs$title) && nzchar(labs$title)) probs <- c(probs, "title: put it in the caption instead")
  ok <- tolower(c(WP$palette$categorical, WP$palette$fill_only, WP$palette$highlight,
                  WP$palette$context, unlist(WP$page), unlist(WP$colormaps)))
  hex <- function(v) { v <- v[!is.na(v)]; if (!length(v)) return(character())
    tolower(rgb(t(col2rgb(v)), maxColorValue = 255)) }
  used <- unique(unlist(lapply(b$data, function(d) c(hex(d$colour), hex(d$fill)))))
  # Colours from gradient scales are interpolated; only flag discrete ones.
  if (!any(vapply(p$scales$scales, function(s) inherits(s, "ScaleContinuous") &&
                  any(s$aesthetics %in% c("colour", "fill")), logical(1)))) {
    bad <- setdiff(used, ok)
    if (length(bad)) probs <- c(probs, paste("colours not in the palette:", paste(bad, collapse = ", ")))
  }
  unique(probs)
}

.json <- function(x) {
  if (is.null(x)) return("null")
  if (is.list(x) && !is.null(names(x)))
    return(paste0("{", paste0('"', names(x), '": ', vapply(x, .json, ""), collapse = ", "), "}"))
  if (is.list(x)) return(paste0("[", paste(vapply(x, .json, ""), collapse = ", "), "]"))
  if (is.character(x)) {
    s <- gsub('"', '\\\\"', gsub("\\\\", "\\\\\\\\", x))
    s <- gsub("\n", "\\\\n", s)
    return(if (length(x) == 1) paste0('"', s, '"') else paste0("[", paste0('"', s, '"', collapse = ", "), "]"))
  }
  if (is.logical(x)) return(tolower(as.character(x)))
  if (length(x) == 1) as.character(x) else paste0("[", paste(x, collapse = ", "), "]")
}

# Script path: given, else the Rscript --file= argument, else NULL.
.wp_script <- function(script) {
  if (!is.null(script)) return(normalizePath(script))
  f <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
  if (length(f)) normalizePath(f[1]) else NULL
}

wp_save <- function(p, name, alt, preset = "main", data = character(), seed = NULL,
                    project = ".", script = NULL, note = "", strict = TRUE) {
  if (length(strsplit(trimws(alt), "\\s+")[[1]]) < 5) stop("alt text is required (a full sentence)")
  if (!preset %in% names(WP$sizes)) stop("unknown preset: ", preset)
  probs <- wp_check(p)
  if (length(probs)) {
    msg <- paste0("plot breaks house rules:\n  - ", paste(probs, collapse = "\n  - "))
    if (strict) stop(msg) else warning(msg)
  }
  wh <- WP$sizes[[preset]]
  out <- file.path(project, WP$output$out_dir, paste0(name, ".", WP$output$format))
  meta <- file.path(project, WP$output$meta_dir, paste0(name, ".json"))
  dir.create(dirname(out), recursive = TRUE, showWarnings = FALSE)
  dir.create(dirname(meta), recursive = TRUE, showWarnings = FALSE)
  dev <- if (requireNamespace("ragg", quietly = TRUE)) ragg::agg_png else "png"
  ggsave(out, p, device = dev, width = wh[1] / 72, height = wh[2] / 72, units = "in",
         dpi = 72 * WP$output$scale, bg = WP$page$background)
  hashes <- lapply(data, function(d) list(path = d, md5 = unname(tools::md5sum(d))))
  pk <- function(n) tryCatch(as.character(utils::packageVersion(n)), error = function(e) NULL)
  side <- list(
    name = name, image = file.path(WP$output$out_dir, basename(out)), alt = alt, note = note,
    preset = preset, size_css_px = wh, scale = WP$output$scale,
    script = .wp_script(script),
    data = hashes, seed = seed, style_version = WP$version,
    language = R.version.string,
    packages = list(ggplot2 = pk("ggplot2"), ragg = pk("ragg")),
    font = .wp_family(),
    created = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")
  )
  writeLines(.json(side), meta, useBytes = TRUE)
  invisible(out)
}

wp_use()
