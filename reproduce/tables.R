###############################################################################
#
# AGD-PSO Framework
#
# File:
#    reproduce/tables.R
#
# Description:
#    Rebuilds every table of the article that is derived from the released
#    per-run data. Table 1 (asymptotic complexity) and Table 2 (parameter
#    values) are not derived from data and are not produced here.
#
#    Each function writes a CSV and checks the regenerated values against the
#    numbers printed in the article. A line beginning MISMATCH means the data
#    and the article disagree; silence means they agree.
#
###############################################################################


# --- Table 3: optimization results on the eight benchmarks ------------------

table3 <- function(dataDir, outDir){

  d <- loadBaseline(dataDir)

  out <- do.call(rbind, lapply(PROBLEMS, function(bm){
    g <- d[d$Benchmark == bm, ]
    row <- data.frame(Problem = bm, stringsAsFactors = FALSE)
    for(alg in c("GA", "PSO", "AGDPSO")){
      x <- g$FitnessCommon[g$Algorithm == alg]
      row[[paste0(alg, "_mean")]] <- mean(x)
      row[[paste0(alg, "_sd")]]   <- stats::sd(x)
      row[[paste0(alg, "_n")]]    <- length(x)
    }
    best <- c("GA", "PSO", "AGDPSO")[which.min(c(row$GA_mean, row$PSO_mean, row$AGDPSO_mean))]
    row$Best <- best
    row
  }))

  emit(out, outDir, "table3_results",
       "Table 3  Optimization results on the eight benchmarks, 31 runs per cell")

  # The values exactly as the article typesets them, as strings, so that each
  # is checked at the precision it is printed at.
  want <- list(
    G01 = c("-11.14", "1.79",  "-7.39",  "1.89",  "-11.46", "2.61"),
    G02 = c("-0.458", "0.079", "-0.604", "0.089", "-0.757", "0.029"),
    G06 = c("3785",   "23678", "22147",  "23402", "-2284",  "8702"),
    G07 = c("61.1",   "60.9",  "52.0",   "59.7",  "28.4",   "4.2"),
    G08 = c("-0.081", "0.027", "-0.096", "0.000", "-0.094", "0.012"),
    G09 = c("692.34", "7.84",  "680.65", "0.02",  "681.15", "0.61"),
    G10 = c("41073",  "10998", "48618",  "11911", "55147",  "16912"),
    G12 = c("-1.0000", "0.0001", "-1.0000", "0.0000", "-1.0000", "0.0000"))

  labels <- c("GA mean", "GA sd", "PSO mean", "PSO sd", "AGD-PSO mean", "AGD-PSO sd")

  for(bm in PROBLEMS){
    r <- out[out$Problem == bm, ]
    got <- c(r$GA_mean, r$GA_sd, r$PSO_mean, r$PSO_sd, r$AGDPSO_mean, r$AGDPSO_sd)
    for(i in seq_along(got))
      expectPrinted(sprintf("Table 3 %s %s", bm, labels[i]), got[i], want[[bm]][i])
  }

  invisible(out)
}


# --- Table 4: Kruskal-Wallis and pairwise Mann-Whitney ----------------------

table4 <- function(dataDir, outDir){

  d <- loadBaseline(dataDir)

  out <- do.call(rbind, lapply(PROBLEMS, function(bm){
    g  <- d[d$Benchmark == bm, ]
    ga <- g$FitnessCommon[g$Algorithm == "GA"]
    ps <- g$FitnessCommon[g$Algorithm == "PSO"]
    ag <- g$FitnessCommon[g$Algorithm == "AGDPSO"]

    kw <- suppressWarnings(stats::kruskal.test(
      list(GA = ga, PSO = ps, AGDPSO = ag))$p.value)

    data.frame(Problem = bm, KruskalWallis = kw,
               GA_vs_AGDPSO  = mwu(ga, ag),
               PSO_vs_AGDPSO = mwu(ps, ag),
               GA_vs_PSO     = mwu(ga, ps),
               stringsAsFactors = FALSE)
  }))

  emit(out, outDir, "table4_tests",
       "Table 4  Kruskal-Wallis with pairwise Mann-Whitney on the common-penalty score")

  want <- list(
    G01 = c(0.778, 4.2e-8),  G02 = c(1.4e-11, 7.0e-10),
    G06 = c(0.010, 8.8e-7),  G07 = c(2.9e-8, 0.013),
    G08 = c(7.6e-11, 0.082), G09 = c(1.5e-11, 6.5e-11),
    G10 = c(0.001, 0.125),   G12 = c(5.1e-13, NA))

  for(bm in PROBLEMS){
    r <- out[out$Problem == bm, ]
    expectP(sprintf("Table 4 %s GA vs AGD-PSO", bm),  r$GA_vs_AGDPSO,  want[[bm]][1])
    expectP(sprintf("Table 4 %s PSO vs AGD-PSO", bm), r$PSO_vs_AGDPSO, want[[bm]][2])
  }

  invisible(out)
}


# --- Table 5: component ablation --------------------------------------------

ablationEffects <- function(d){

  do.call(rbind, lapply(levels(droplevels(d$Benchmark)), function(bm){

    g <- d[d$Benchmark == bm, ]
    cells <- lapply(ABLATION_ARMS, function(v) g$FitnessCommon[g$Variant == v])
    names(cells) <- ABLATION_ARMS

    sp <- pooledSd(cells)

    # the effect of density-driven mutation, measured in the GA core
    dDensity <- (mean(cells$ga_density) - mean(cells$ga_fixed)) / sp
    # the effect of the PSO refinement, measured with density mutation on
    dRefine  <- (mean(cells$hybrid_density) - mean(cells$ga_density)) / sp

    data.frame(Problem = bm,
               PooledSd      = sp,
               Delta_density = dDensity,
               p_density     = mwu(cells$ga_density, cells$ga_fixed),
               Delta_refine  = dRefine,
               p_refine      = mwu(cells$hybrid_density, cells$ga_density),
               stringsAsFactors = FALSE)
  }))
}

table5 <- function(dataDir, outDir){

  out <- ablationEffects(loadAblation(dataDir, "sd"))

  emit(out, outDir, "table5_ablation",
       "Table 5  Effect of each mechanism, in pooled standard deviations")

  want <- list(
    G01 = c(-0.17, 0.248,   0.01, 0.888),
    G02 = c(-5.57, 1.1e-10, 0.19, 8.9e-4),
    G06 = c(-0.96, 0.005,   0.18, 0.117),
    G07 = c(-1.01, 5.4e-6, -0.04, 0.005),
    G08 = c(-0.44, 0.014,  -0.24, 1.2e-9),
    G09 = c(-1.34, 1.1e-4, -0.72, 9.4e-11),
    G10 = c(-0.43, 0.026,   1.39, 2.8e-6),
    G12 = c(-0.45, 0.001,   0.00, 1.9e-12))

  for(bm in PROBLEMS){
    r <- out[out$Problem == bm, ]
    w <- want[[bm]]
    expect (sprintf("Table 5 %s delta density", bm), r$Delta_density, w[1], 0.006)
    expectP(sprintf("Table 5 %s p density", bm),     r$p_density,     w[2])
    expect (sprintf("Table 5 %s delta refine", bm),  r$Delta_refine,  w[3], 0.006)
    expectP(sprintf("Table 5 %s p refine", bm),      r$p_refine,      w[4])
  }

  # the claim the abstract and the conclusions make about this table
  improves <- sum(out$Delta_density < 0 & out$p_density < 0.05)
  degrades <- sum(out$Delta_density > 0 & out$p_density < 0.05)
  cat(sprintf("\n  density-driven mutation improves significantly on %d of 8 and degrades on %d",
              improves, degrades), "\n")
  if(improves != 7 || degrades != 0)
    cat("  MISMATCH  the article states seven improvements and no degradation\n")

  invisible(out)
}


# --- Table 6: elitism rule ---------------------------------------------------

table6 <- function(dataDir, outDir){

  d <- loadElitism(dataDir)
  problems <- levels(droplevels(d$Benchmark))

  out <- do.call(rbind, lapply(problems, function(bm){
    g  <- d[d$Benchmark == bm, ]
    pe <- g$FitnessCommon[g$Variant == "elitism_penalized"]
    fe <- g$FitnessCommon[g$Variant == "elitism_feasibility"]
    diff <- mean(fe) - mean(pe)

    data.frame(Problem = bm,
               Penalized_mean   = mean(pe),
               Feasibility_mean = mean(fe),
               Difference       = diff,
               PooledSd         = sqrt((stats::var(pe) + stats::var(fe)) / 2),
               p                = mwu(fe, pe),
               Verdict = if(isTRUE(all.equal(diff, 0))) "identical"
                         else if(diff < 0) "feasibility better" else "feasibility worse",
               stringsAsFactors = FALSE)
  }))

  emit(out, outDir, "table6_elitism",
       "Table 6  Penalized-fitness elitism against the feasibility-preserving rule")

  better    <- sum(out$Verdict == "feasibility better")
  identical <- sum(out$Verdict == "identical")
  worse     <- sum(out$Verdict == "feasibility worse")
  cat(sprintf("\n  feasibility rule better on %d, identical on %d, worse on %d; smallest p %.3f\n",
              better, identical, worse, min(out$p, na.rm = TRUE)))
  if(better != 4 || identical != 2 || worse != 1)
    cat("  MISMATCH  the article states four better, two identical, one worse\n")
  if(min(out$p, na.rm = TRUE) < 0.05)
    cat("  MISMATCH  the article states the difference is significant on none\n")

  invisible(out)
}


# --- Table 7: fixed evaluation budget ---------------------------------------

table7 <- function(dataDir, outDir){

  d <- readRuns(dataDir, "E1_population_sweep_fixed_budget.csv")
  Ns <- sort(unique(d$N))

  out <- do.call(rbind, lapply(sort(unique(d$Benchmark)), function(bm){
    row <- data.frame(Problem = bm, stringsAsFactors = FALSE)
    for(n in Ns){
      g <- d[d$Benchmark == bm & d$N == n, ]
      ratio <- mean(g$TimeSeconds[g$Algorithm == "AGDPSO"]) /
               mean(g$TimeSeconds[g$Algorithm == "GA"])
      row[[paste0("N", n)]] <- ratio
    }
    row
  }))

  emit(out, outDir, "table7_fixed_budget",
       "Table 7  Fixed evaluation budget: AGD-PSO/GA wall-clock ratio against population size")

  vals <- unlist(out[, -1])
  cat(sprintf("\n  ratio across the grid: %.2f to %.2f\n", min(vals), max(vals)))
  expect("Table 7 minimum ratio", min(vals), 1.44, 0.006)
  expect("Table 7 maximum ratio", max(vals), 1.67, 0.006)

  invisible(out)
}


# --- Table 8: fixed generation count on G06 ---------------------------------

#' Fit the diversity stage against population size at a fixed generation count,
#' and find where it overtakes the rest of the algorithm.
#'
#' Two conventions appear in the article and this function reproduces both,
#' because Table 8 and Table S4 were computed in different sessions and do not
#' use the same one. They give crossovers about 1% apart, which is well inside
#' the interval the article quotes, but a reader comparing the two tables
#' directly should know they are not on the same basis.
#'
#'   basis = "body"        as Table 8: the remainder is wall-clock time minus
#'                         the diversity stage, fitted with an intercept, so
#'                         it carries the few per cent of the run that the
#'                         three stage timers do not account for. R squared is
#'                         computed on the five cell means.
#'
#'   basis = "supplement"  as Table S4: the remainder is the sum of the
#'                         variation and evaluation stages, fitted through the
#'                         origin. R squared is computed on the individual
#'                         runs, so within-cell scatter counts against the fit
#'                         and the values are lower.
diversityFit <- function(d, basis = c("supplement", "body")){

  basis <- match.arg(basis)
  a <- d[d$Algorithm == "AGDPSO", ]

  cell <- stats::aggregate(
    cbind(TimeDiversity, TimeVariation, TimeEvaluation, TimeSeconds) ~ N,
    data = a, FUN = mean)
  N <- cell$N

  # the coefficients of c + b N^2 always come from the cell means
  quad <- stats::lm(cell$TimeDiversity ~ I(N^2))
  cc <- stats::coef(quad)[[1]]
  bb <- stats::coef(quad)[[2]]

  if(basis == "body"){
    r2q <- summary(quad)$r.squared
    r2l <- summary(stats::lm(cell$TimeDiversity ~ N))$r.squared
    rest  <- cell$TimeSeconds - cell$TimeDiversity
    fit   <- stats::coef(stats::lm(rest ~ N))
    inter <- fit[[1]]
    slope <- fit[[2]]
  } else {
    r2q <- summary(stats::lm(a$TimeDiversity ~ I(a$N^2)))$r.squared
    r2l <- summary(stats::lm(a$TimeDiversity ~ a$N))$r.squared
    rest  <- cell$TimeVariation + cell$TimeEvaluation
    inter <- 0
    slope <- stats::coef(stats::lm(rest ~ 0 + N))[[1]]
  }

  # the larger root of b N^2 - slope N + (c - intercept) = 0
  disc  <- slope^2 - 4 * bb * (cc - inter)
  nstar <- if(disc > 0) (slope + sqrt(disc)) / (2 * bb) else NA_real_

  list(c = cc, b = bb,
       r2_quadratic = r2q, r2_linear = r2l,
       slope_rest = slope, intercept_rest = inter,
       nStar = nstar, cell = cell)
}

table8 <- function(dataDir, outDir){

  d <- readRuns(dataDir, "E2_population_sweep_fixed_generations.csv")
  f <- diversityFit(d, basis = "body")

  cell <- f$cell
  ratios <- cell$TimeDiversity[-1] / cell$TimeDiversity[-nrow(cell)]

  out <- data.frame(
    N             = cell$N,
    DiversityMean = cell$TimeDiversity,
    RatioToPrevious = c(NA, ratios),
    stringsAsFactors = FALSE)

  emit(out, outDir, "table8_fixed_generations_G06",
       "Table 8  Fixed generation count (G = 999) on G06: cost of the diversity stage")

  cat(sprintf("\n  fit  c = %.2f s, b = %.2e, R2 quadratic %.4f against linear %.4f, N* = %.0f\n",
              f$c, f$b, f$r2_quadratic, f$r2_linear, f$nStar))

  expect("Table 8 c",             f$c,            0.63,    0.006)
  expect("Table 8 b",             f$b,            5.94e-5, 5e-7)
  expect("Table 8 R2 quadratic",  f$r2_quadratic, 0.9995,  0.0001)
  expect("Table 8 R2 linear",     f$r2_linear,    0.9580,  0.0001)
  expect("Table 8 N*",            f$nStar,        3379,    3)
  for(i in seq_along(ratios))
    expect(sprintf("Table 8 doubling ratio %d", i), ratios[i],
           c(1.33, 1.76, 2.39, 3.25)[i], 0.006)

  invisible(out)
}


# --- Table 9 and Table S2: approximately equal time -------------------------

table9 <- function(dataDir, outDir){

  d <- readRuns(dataDir, "E11_approximately_equal_time.csv")
  d$hit <- !is.na(d$TargetNFE) & d$TargetNFE > 0

  out <- do.call(rbind, lapply(PROBLEMS, function(bm){
    do.call(rbind, lapply(c("GA", "PSO", "AGDPSO"), function(alg){
      g <- d[d$Benchmark == bm & d$Algorithm == alg, ]
      data.frame(Problem = bm, Algorithm = alg,
                 Budget      = max(g$MaxNFE),
                 MedianTime  = stats::median(g$TimeSeconds),
                 Mean        = mean(g$FitnessCommon),
                 Sd          = stats::sd(g$FitnessCommon),
                 TargetHits  = sum(g$hit),
                 stringsAsFactors = FALSE)
    }))
  }))

  emit(out, outDir, "table9_equal_time",
       "Table 9  Approximately equal-time comparison, 31 runs per cell")

  wantHits <- list(G01 = c(2, 0, 6),   G02 = c(0, 0, 2),
                   G06 = c(0, 0, 12),  G07 = c(0, 2, 1),
                   G08 = c(23, 31, 30), G09 = c(8, 31, 31),
                   G10 = c(0, 0, 0),   G12 = c(31, 31, 31))
  for(bm in PROBLEMS){
    r <- out[out$Problem == bm, ]
    for(i in 1:3)
      expect(sprintf("Table 9 %s target hits %s", bm, r$Algorithm[i]),
             r$TargetHits[i], wantHits[[bm]][i], 0)
  }

  # Table S2: how far the equalisation actually fell from parity
  ref <- out$MedianTime[out$Algorithm == "AGDPSO"]
  names(ref) <- out$Problem[out$Algorithm == "AGDPSO"]
  dev <- out[out$Algorithm != "AGDPSO", c("Problem", "Algorithm", "MedianTime")]
  dev$DeviationPct <- 100 * (dev$MedianTime / ref[dev$Problem] - 1)

  emit(dev, outDir, "tableS2_realized_time",
       "Table S2  Realized wall-clock time against the AGD-PSO reference")

  within <- sum(abs(dev$DeviationPct) <= 5)
  short  <- sum(dev$DeviationPct < -5)
  over   <- sum(dev$DeviationPct > 5)
  cat(sprintf("\n  %d cells within 5%%, %d gave the baseline more than 5%% less time, %d more than 5%% more\n",
              within, short, over))
  if(within != 8 || short != 6 || over != 2)
    cat("  MISMATCH  the article states eight, six and two\n")

  invisible(out)
}


# --- Table S3: the full ablation grid ---------------------------------------

tableS3 <- function(dataDir, outDir){

  out <- do.call(rbind, lapply(c("sd", "fixed"), function(radius){
    d <- loadAblation(dataDir, radius)
    do.call(rbind, lapply(levels(droplevels(d$Benchmark)), function(bm){
      do.call(rbind, lapply(ABLATION_ARMS, function(v){
        x <- d$FitnessCommon[d$Benchmark == bm & d$Variant == v]
        data.frame(Radius = radius, Problem = bm, Arm = v,
                   Mean = mean(x), Sd = stats::sd(x), Runs = length(x),
                   stringsAsFactors = FALSE)
      }))
    }))
  }))

  emit(out, outDir, "tableS3_ablation_full",
       "Table S3  Full component ablation, 31 runs per cell, both vision-radius rules")

  invisible(out)
}


# --- Tables S4 and S5: the fixed-generation sweep across the suite ----------

tableS4 <- function(dataDir, outDir){

  suite <- readRuns(dataDir, "E2_population_sweep_fixed_generations_suite.csv")
  g06   <- readRuns(dataDir, "E2_population_sweep_fixed_generations.csv")

  rows <- lapply(sort(unique(suite$Benchmark)), function(bm) {
    d <- suite[suite$Benchmark == bm, ]
    f <- diversityFit(d, basis = "supplement")
    cell <- f$cell
    data.frame(Problem = bm, D = d$Dimension[1],
               c = f$c, b = f$b,
               R2_quadratic = f$r2_quadratic, R2_linear = f$r2_linear,
               Ratio_400_200 = cell$TimeDiversity[cell$N == 400] /
                               cell$TimeDiversity[cell$N == 200],
               nStar = f$nStar, Session = "this sweep",
               stringsAsFactors = FALSE)
  })

  f6 <- diversityFit(g06, basis = "supplement")
  c6 <- f6$cell
  rows[[length(rows) + 1]] <- data.frame(
    Problem = "G06", D = g06$Dimension[1],
    c = f6$c, b = f6$b,
    R2_quadratic = f6$r2_quadratic, R2_linear = f6$r2_linear,
    Ratio_400_200 = c6$TimeDiversity[c6$N == 400] / c6$TimeDiversity[c6$N == 200],
    nStar = f6$nStar, Session = "body, earlier session",
    stringsAsFactors = FALSE)

  out <- do.call(rbind, rows)
  out <- out[order(match(out$Problem, PROBLEMS)), ]

  emit(out, outDir, "tableS4_fixed_generations_suite",
       "Table S4  Fixed generation count across the suite: fit of the diversity stage")

  want <- list(G01 = c(1.05, 7.29, 0.9971, 0.9683, 2.93, 3581),
               G02 = c(1.14, 8.86, 0.9959, 0.9598, 3.09, 3382),
               G07 = c(0.97, 7.41, 0.9887, 0.9556, 3.02, 3477),
               G08 = c(0.68, 7.27, 0.9986, 0.9520, 3.46, 3109),
               G09 = c(0.78, 8.06, 0.9995, 0.9526, 3.42, 3001),
               G10 = c(0.85, 7.66, 0.9892, 0.9482, 3.28, 3199),
               G12 = c(0.67, 7.66, 0.9986, 0.9475, 3.59, 3335))

  for(bm in names(want)){
    r <- out[out$Problem == bm, ]
    w <- want[[bm]]
    expect(sprintf("Table S4 %s c", bm),       r$c,              w[1], 0.006)
    expect(sprintf("Table S4 %s b", bm),       r$b * 1e5,        w[2], 0.006)
    expect(sprintf("Table S4 %s R2 quad", bm), r$R2_quadratic,   w[3], 0.0001)
    expect(sprintf("Table S4 %s R2 lin", bm),  r$R2_linear,      w[4], 0.0001)
    expect(sprintf("Table S4 %s ratio", bm),   r$Ratio_400_200,  w[5], 0.006)
    expect(sprintf("Table S4 %s N*", bm),      r$nStar,          w[6], 2)
  }

  invisible(out)
}

tableS5 <- function(dataDir, outDir){

  suite <- readRuns(dataDir, "E2_population_sweep_fixed_generations_suite.csv")
  g06   <- readRuns(dataDir, "E2_population_sweep_fixed_generations.csv")
  g06$Benchmark <- "G06"

  common <- intersect(names(suite), names(g06))
  d <- rbind(suite[, common], g06[, common])
  Ns <- sort(unique(d$N))

  out <- do.call(rbind, lapply(PROBLEMS, function(bm){
    g <- d[d$Benchmark == bm, ]
    if(nrow(g) == 0) return(NULL)
    ratio <- vapply(Ns, function(n){
      h <- g[g$N == n, ]
      mean(h$TimeSeconds[h$Algorithm == "AGDPSO"]) /
        mean(h$TimeSeconds[h$Algorithm == "GA"])
    }, numeric(1))
    # what the N = 25 cell predicts at N = 400 if the ratio grew as 1 + kN
    k <- (ratio[1] - 1) / Ns[1]
    predicted <- 1 + k * 400
    row <- data.frame(Problem = bm, D = g$Dimension[1], stringsAsFactors = FALSE)
    for(i in seq_along(Ns)) row[[paste0("N", Ns[i])]] <- ratio[i]
    row$Predicted_N400 <- predicted
    row$Measured_over_predicted <- ratio[length(ratio)] / predicted
    row$Slope_logN <- stats::coef(stats::lm(log(ratio) ~ log(Ns)))[[2]]
    row
  }))

  emit(out, outDir, "tableS5_ratio_grid",
       "Table S5  Fixed generation count: AGD-PSO/GA wall-clock ratio against population size")

  cat(sprintf("\n  slope in log N: %+.3f to %+.3f | measured/predicted: %.1f%% to %.1f%%\n",
              min(out$Slope_logN), max(out$Slope_logN),
              100 * min(out$Measured_over_predicted),
              100 * max(out$Measured_over_predicted)))
  expect("Table S5 minimum slope", min(out$Slope_logN), -0.087, 0.002)
  expect("Table S5 maximum slope", max(out$Slope_logN), +0.055, 0.002)

  invisible(out)
}
