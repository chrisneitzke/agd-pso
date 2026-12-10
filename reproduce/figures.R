###############################################################################
#
# AGD-PSO Framework
#
# File:
#    reproduce/figures.R
#
# Description:
#    Rebuilds Figure 1 and Figure 2 from the released per-run data.
#
#    These draw the same quantities, from the same files, as the figures in
#    the article. The published PDFs were rendered by a separate plotting
#    pass, so line weights, fonts and panel proportions differ; the curves and
#    the values on the axes do not.
#
###############################################################################


# --- shared drawing settings -------------------------------------------------

# One colour and line type per arm, used identically in every panel of
# Figure 1 so that the legend of panel (a) applies to all four, as its caption
# states.
ARM_LEVELS <- c("ga_fixed/sd", "ga_density/fixed", "ga_density/sd", "hybrid_density/sd")
ARM_LABELS <- c("GA core, fixed rate",
                "GA core, density, published radius",
                "GA core, density, dispersion radius",
                "full algorithm, dispersion radius")
ARM_COLS   <- c("#8c8c8c", "#c0504d", "#1b6ca8", "#15607a")
ARM_LTY    <- c(2, 4, 1, 1)
ARM_LWD    <- c(1.4, 1.4, 1.6, 2.2)

SMOOTH_WINDOW <- 21   # centred moving average, in generations

openPdf <- function(outDir, name, width = 3.4, height = 3.25){
  dir.create(outDir, showWarnings = FALSE, recursive = TRUE)
  path <- file.path(outDir, paste0(name, ".pdf"))
  grDevices::pdf(path, width = width, height = height, pointsize = 8)
  # the top margin carries a two-line title; 3.6 lines leaves both clear of
  # the plot box, which 2.2 did not
  graphics::par(mar = c(3.3, 3.5, 3.6, 0.8), mgp = c(2.1, 0.7, 0),
                tcl = -0.25, cex.axis = 0.95, cex.lab = 1.0, las = 1)
  path
}

closePdf <- function(path){
  grDevices::dev.off()
  cat("  written to ", path, "\n", sep = "")
}

#' Centred moving average. The ends are averaged over the part of the window
#' that exists, so the curve runs the full width of the axis rather than
#' stopping ten generations short at each end.
smooth <- function(y, k = SMOOTH_WINDOW){
  n <- length(y); half <- (k - 1) %/% 2
  vapply(seq_len(n), function(i){
    mean(y[max(1, i - half):min(n, i + half)])
  }, numeric(1))
}

#' Mean over runs of one column, by generation, for one arm.
armSeries <- function(d, arm, column){
  parts <- strsplit(arm, "/", fixed = TRUE)[[1]]
  g <- d[d$Variant == parts[1] & d$VisionMode == parts[2], ]
  agg <- stats::aggregate(g[[column]], by = list(Generation = g$Generation), FUN = mean)
  names(agg)[2] <- "value"
  agg[order(agg$Generation), ]
}

#' The legend of panel (a) applies to all four panels, as the caption states,
#' so it is drawn once. It is placed by data coordinates rather than by corner:
#' in panel (a) the curves occupy the top of the range and the floor the
#' bottom, and the band between them is the only area free of data.
armLegend <- function(x, y, cex = 0.72){
  graphics::legend(x, y, legend = ARM_LABELS, col = ARM_COLS, lty = ARM_LTY,
                   lwd = ARM_LWD, bty = "n", cex = cex, seg.len = 2.2,
                   y.intersp = 1.15, xpd = NA)
}


# --- Figure 1: trajectories --------------------------------------------------

trajectoryPanel <- function(d, column, ylab, title, outDir, name,
                            log = "", ylim = NULL, legendXY = NULL){

  series <- lapply(ARM_LEVELS, function(a) armSeries(d, a, column))
  ys <- unlist(lapply(series, function(s) smooth(s$value)))
  if(is.null(ylim)) ylim <- range(ys, finite = TRUE)

  path <- openPdf(outDir, name)
  graphics::plot(NA, xlim = c(0, 999), ylim = ylim, log = log,
                 xlab = "Generation", ylab = ylab, yaxt = if(log == "y") "n" else "s")
  if(log == "y"){
    at <- c(0.02, 0.05, 0.1, 0.2, 0.5, 1.0)
    at <- at[at >= ylim[1] & at <= ylim[2]]
    graphics::axis(2, at = at, labels = format(at, trim = TRUE))
  }
  for(i in seq_along(series))
    graphics::lines(series[[i]]$Generation, smooth(series[[i]]$value),
                    col = ARM_COLS[i], lty = ARM_LTY[i], lwd = ARM_LWD[i])
  graphics::title(main = title, adj = 0, cex.main = 1.0, font.main = 1, line = 1.0)
  if(!is.null(legendXY)) armLegend(legendXY[1], legendXY[2])
  closePdf(path)
}

figure1 <- function(dataDir, outDir){

  cat("\nFigure 1  Trajectories under the four configurations\n")
  cat("----------------------------------------------------\n")

  g02 <- readRuns(dataDir, "trajectories_G02.csv")
  g07 <- readRuns(dataDir, "trajectories_G07.csv")

  trajectoryPanel(g02, "MutationRate", "Realized mutation rate",
                  "(a) The published radius pins\nthe rate to its floor",
                  outDir, "Fig1a", ylim = c(0.004, 0.042),
                  legendXY = c(150, 0.0265))

  trajectoryPanel(g02, "Diversity", "Population dispersion",
                  "(b) Dispersion separates\nand stays separated",
                  outDir, "Fig1b", log = "y")

  trajectoryPanel(g02, "FeasibleFraction", "Feasible fraction of the population",
                  "(c) G02: feasibility is\nheld, not found",
                  outDir, "Fig1c")

  trajectoryPanel(g07, "FeasibleFraction", "Feasible fraction of the population",
                  "(d) G07: feasibility\nmust be found",
                  outDir, "Fig1d")

  # the quantities Section 5.5 reads off these panels
  late <- function(d, arm, col){
    s <- armSeries(d, arm, col); mean(s$value[s$Generation > 899])
  }
  fall <- function(d, arm){
    s <- armSeries(d, arm, "Diversity")
    100 * (1 - s$value[s$Generation == 999] / s$value[s$Generation == 10])
  }

  cat(sprintf("\n  G02 settled mutation rate, dispersion radius: %.3f and %.3f (floor %.4f)\n",
              late(g02, "ga_density/sd", "MutationRate"),
              late(g02, "hybrid_density/sd", "MutationRate"),
              late(g02, "ga_density/fixed", "MutationRate")))
  cat(sprintf("  G07 settled mutation rate, dispersion radius: %.4f and %.4f\n",
              late(g07, "ga_density/sd", "MutationRate"),
              late(g07, "hybrid_density/sd", "MutationRate")))
  cat(sprintf("  G02 dispersion fall, generation 10 to 999, active arms: %.1f%% and %.1f%%\n",
              fall(g02, "ga_density/sd"), fall(g02, "hybrid_density/sd")))

  expect("Figure 1 G02 settled rate, GA core",
         late(g02, "ga_density/sd", "MutationRate"), 0.029, 0.0006)
  expect("Figure 1 G02 settled rate, full algorithm",
         late(g02, "hybrid_density/sd", "MutationRate"), 0.034, 0.0006)
  expect("Figure 1 G07 settled rate, GA core",
         late(g07, "ga_density/sd", "MutationRate"), 0.0158, 0.0001)
  expect("Figure 1 G07 settled rate, full algorithm",
         late(g07, "hybrid_density/sd", "MutationRate"), 0.0220, 0.0001)
  expect("Figure 1 G02 dispersion fall, GA core", fall(g02, "ga_density/sd"), 64.7, 0.06)
  expect("Figure 1 G02 dispersion fall, full algorithm",
         fall(g02, "hybrid_density/sd"), 68.5, 0.06)

  invisible(NULL)
}


# --- Figure 2: cost of the diversity stage ----------------------------------

figure2 <- function(dataDir, outDir){

  cat("\nFigure 2  Cost of the diversity stage\n")
  cat("--------------------------------------\n")

  # (a) population size on G06 under the two termination protocols
  budget <- readRuns(dataDir, "E1_population_sweep_fixed_budget.csv")
  budget <- budget[budget$Benchmark == "G06" & budget$Algorithm == "AGDPSO", ]
  gens   <- readRuns(dataDir, "E2_population_sweep_fixed_generations.csv")
  gens   <- gens[gens$Algorithm == "AGDPSO", ]

  cellOf <- function(d){
    m <- stats::aggregate(TimeDiversity ~ N, d, mean)
    s <- stats::aggregate(TimeDiversity ~ N, d, function(x) stats::sd(x)/sqrt(length(x)))
    data.frame(N = m$N, mean = m$TimeDiversity, se = s$TimeDiversity)
  }
  cb <- cellOf(budget)
  cg <- cellOf(gens)

  path <- openPdf(outDir, "Fig2a")
  graphics::plot(NA, xlim = range(cb$N), ylim = range(c(cb$mean, cg$mean)),
                 log = "xy", xaxt = "n", yaxt = "n",
                 xlab = "Population size N", ylab = "Diversity stage (s)")
  graphics::axis(1, at = cb$N, labels = cb$N)
  yat <- c(0.5, 1, 2, 5, 10)
  graphics::axis(2, at = yat, labels = format(yat, trim = TRUE))

  grid <- exp(seq(log(min(cb$N)), log(max(cb$N)), length.out = 200))
  # at a fixed generation count the stage is c + b N^2
  fg <- stats::coef(stats::lm(cg$mean ~ I(cg$N^2)))
  graphics::lines(grid, fg[[1]] + fg[[2]] * grid^2, col = "#c0504d", lty = 2, lwd = 0.9)
  # at a fixed budget the generation count falls as N rises, leaving a/N + bN
  fb <- stats::coef(stats::lm(cb$mean ~ 0 + I(1/cb$N) + cb$N))
  graphics::lines(grid, fb[[1]]/grid + fb[[2]] * grid, col = "#1b6ca8", lty = 2, lwd = 0.9)

  for(k in seq_len(nrow(cg)))
    graphics::arrows(cg$N[k], cg$mean[k] - cg$se[k], cg$N[k], cg$mean[k] + cg$se[k],
                     angle = 90, code = 3, length = 0.02, col = "#c0504d")
  for(k in seq_len(nrow(cb)))
    graphics::arrows(cb$N[k], cb$mean[k] - cb$se[k], cb$N[k], cb$mean[k] + cb$se[k],
                     angle = 90, code = 3, length = 0.02, col = "#1b6ca8")
  graphics::lines(cg$N, cg$mean, col = "#c0504d", lwd = 1.6)
  graphics::points(cg$N, cg$mean, col = "#c0504d", pch = 15, cex = 0.8)
  graphics::lines(cb$N, cb$mean, col = "#1b6ca8", lwd = 1.6)
  graphics::points(cb$N, cb$mean, col = "#1b6ca8", pch = 16, cex = 0.8)
  graphics::legend("topleft", legend = c("fixed G", "fixed budget"),
                   col = c("#c0504d", "#1b6ca8"), pch = c(15, 16), lwd = 1.6,
                   bty = "n", cex = 0.8)
  graphics::title(main = "(a) A fixed budget cancels\nthe quadratic term",
                  adj = 0, cex.main = 1.0, font.main = 1, line = 0.8)
  closePdf(path)

  # (b) dimension on G02, two independent sessions
  d2 <- readRuns(dataDir, "E3_dimension_sweep_run2.csv")
  d1 <- readRuns(dataDir, "E3_dimension_sweep_run1.csv")
  cellD <- function(d){
    d <- d[d$Benchmark == "G02" & d$Algorithm == "AGDPSO", ]
    m <- stats::aggregate(TimeDiversity ~ Dimension, d, mean)
    s <- stats::aggregate(TimeDiversity ~ Dimension, d,
                          function(x) stats::sd(x)/sqrt(length(x)))
    data.frame(D = m$Dimension, mean = m$TimeDiversity, se = s$TimeDiversity)
  }
  c2 <- cellD(d2); c1 <- cellD(d1)

  fit   <- stats::coef(stats::lm(c2$mean ~ c2$D))
  cross <- fit[[1]] / fit[[2]]

  path <- openPdf(outDir, "Fig2b")
  graphics::plot(NA, xlim = c(0, 66), ylim = range(c(c1$mean, c2$mean)) * c(0.96, 1.08),
                 xlab = "Dimension D", ylab = "Diversity stage (s)")
  graphics::abline(v = cross, col = "#8c8c8c", lty = 3, lwd = 0.8)
  graphics::lines(c(0, 66), fit[[1]] + fit[[2]] * c(0, 66),
                  col = "#1b6ca8", lty = 2, lwd = 0.9)
  for(k in seq_len(nrow(c2)))
    graphics::arrows(c2$D[k], c2$mean[k] - c2$se[k], c2$D[k], c2$mean[k] + c2$se[k],
                     angle = 90, code = 3, length = 0.02, col = "#1b6ca8")
  graphics::lines(c2$D, c2$mean, col = "#1b6ca8", lwd = 1.6)
  graphics::points(c2$D, c2$mean, col = "#1b6ca8", pch = 16, cex = 0.8)
  graphics::points(c1$D, c1$mean, col = "#8c8c8c", pch = 17, cex = 0.8)
  graphics::text(cross + 2.5, graphics::par("usr")[3] * 0.1 + graphics::par("usr")[4] * 0.9,
                 substitute(D %~~% v, list(v = round(cross))), col = "#595959", cex = 0.85)
  graphics::legend("topleft", legend = c("run 2", "run 1"),
                   col = c("#1b6ca8", "#8c8c8c"), pch = c(16, 17),
                   lwd = c(1.6, NA), bty = "n", cex = 0.8)
  graphics::title(main = "(b) Cost affine in D,\nreplicated",
                  adj = 0, cex.main = 1.0, font.main = 1, line = 0.8)
  closePdf(path)

  cat(sprintf("\n  dimension fit: %.3f + %.5f D, R2 %.4f, crossover D = %.1f\n",
              fit[[1]], fit[[2]],
              summary(stats::lm(c2$mean ~ c2$D))$r.squared, cross))
  expect("Figure 2b intercept",  fit[[1]], 1.480, 0.0006)
  expect("Figure 2b slope",      fit[[2]], 0.03449, 0.000006)
  expect("Figure 2b crossover",  cross,   42.9, 0.06)

  invisible(NULL)
}
