###############################################################################
#
# AGD-PSO Framework
#
# File:
#    reproduce/common.R
#
# Description:
#    Loading and shared helpers for the regeneration scripts. These scripts
#    read the released per-run data and rebuild the tables and figures of the
#    article. They never run the optimizer; see reproduce/README section
#    "Regenerating against re-running".
#
###############################################################################

# ---------------------------------------------------------------------------
# Constants that define the comparison basis. These are properties of the
# released data, not free parameters: changing them does not reproduce the
# article.
# ---------------------------------------------------------------------------

# The common penalty coefficient under which every score is compared.
LAMBDA_COMMON <- 49951

# A returned solution counts as feasible at or below this aggregated violation.
FEASIBLE_TOLERANCE <- 1e-6

# The eight problems, in the numerical order the article uses.
PROBLEMS <- c("G01", "G02", "G06", "G07", "G08", "G09", "G10", "G12")

# The four cells of the 2x2 ablation.
ABLATION_ARMS <- c("ga_fixed", "ga_density", "hybrid_fixed", "hybrid_density")


# ---------------------------------------------------------------------------
# Loading
# ---------------------------------------------------------------------------

#' Read one released CSV from the data directory.
#'
#' Rows whose Variant begins with "drift_" are the stability probes: one fixed
#' configuration re-run at the start, midpoint and end of each sweep so that
#' machine drift can be measured. They are not experimental results and are
#' dropped here. Pass keepProbes = TRUE to recover them.
readRuns <- function(dataDir, file, keepProbes = FALSE){

  path <- file.path(dataDir, file)

  if(!file.exists(path)){
    stop("missing released data file: ", path,
         "\n  The regeneration scripts read the per-run data package, not the",
         "\n  repository. Point --data at the directory that holds it.")
  }

  d <- utils::read.csv(path, stringsAsFactors = FALSE)

  if(!keepProbes && "Variant" %in% names(d)){
    d <- d[!startsWith(as.character(d$Variant), "drift_"), , drop = FALSE]
  }

  d
}

#' Read several files and stack them.
readAll <- function(dataDir, files, keepProbes = FALSE){
  parts <- lapply(files, function(f) readRuns(dataDir, f, keepProbes))
  common <- Reduce(intersect, lapply(parts, names))
  do.call(rbind, lapply(parts, function(p) p[, common, drop = FALSE]))
}

#' The baseline runs behind Table 3 and Table 4: every algorithm at the same
#' budget of 100,000 evaluations, 31 runs, assembled across the sweeps that
#' produced them as the suite grew.
loadBaseline <- function(dataDir){

  d <- readAll(dataDir, c("E0_baseline_G01_G06_G10.csv",
                          "E7_baseline_G02.csv",
                          "E9_G07_G08.csv",
                          "E10_G09_G12.csv"))

  d <- d[d$Variant == "published" & d$MaxNFE == 100000, , drop = FALSE]
  d <- d[!duplicated(d[, c("Benchmark", "Algorithm", "Run", "Seed")]), , drop = FALSE]
  d$Benchmark <- factor(d$Benchmark, levels = PROBLEMS)
  d
}

#' The four ablation cells on every problem, under the dispersion-based radius
#' that the reported results use.
loadAblation <- function(dataDir, radius = c("sd", "fixed")){

  radius <- match.arg(radius)

  files <- if(radius == "sd"){
    c("E5_ablation_dispersion_radius_G01_G06_G10.csv",
      "E8_ablation_G02.csv", "E9_G07_G08.csv", "E10_G09_G12.csv")
  } else {
    c("E5_ablation_fixed_radius_G01_G06_G10.csv")
  }

  d <- readAll(dataDir, files)
  d <- d[d$Variant %in% ABLATION_ARMS, , drop = FALSE]
  if("VisionMode" %in% names(d)) d <- d[d$VisionMode == radius, , drop = FALSE]
  d <- d[!duplicated(d[, c("Benchmark", "Variant", "Run", "Seed")]), , drop = FALSE]
  d$Benchmark <- factor(d$Benchmark, levels = PROBLEMS)
  d
}

#' The two elitism rules, on the seven problems where both were run.
loadElitism <- function(dataDir){
  d <- readAll(dataDir, c("E6_elitism_G01_G06_G10.csv",
                          "E9_G07_G08.csv", "E10_G09_G12.csv"))
  d <- d[d$Variant %in% c("elitism_penalized", "elitism_feasibility"), , drop = FALSE]
  d <- d[!duplicated(d[, c("Benchmark", "Variant", "Run", "Seed")]), , drop = FALSE]
  d$Benchmark <- factor(d$Benchmark, levels = PROBLEMS)
  d
}


# ---------------------------------------------------------------------------
# Statistics used by more than one table
# ---------------------------------------------------------------------------

#' Pooled standard deviation over k cells, each contributing its own variance.
#' This is the denominator of the standardized differences in Table 5; the
#' caption states it as s_p = sqrt( (1/k) * sum_k s_k^2 ).
pooledSd <- function(cells){
  sqrt(mean(vapply(cells, stats::var, numeric(1))))
}

#' Two-sided Mann-Whitney, returned as a bare p-value. Ties make the normal
#' approximation the right default, so exact = FALSE is deliberate and is what
#' the reported p-values use.
#'
#' The guard is exact equality, not approximate. Two arms can differ by less
#' than a floating-point whisker and still be separated by a rank test: on G12
#' the PSO refinement moves the mean by about 6e-9 and the test returns
#' p = 1.9e-12, which the article reports. Only arms that are bit-for-bit
#' identical have no test to run.
mwu <- function(x, y){
  if(length(x) == 0 || length(y) == 0) return(NA_real_)
  if(identical(sort(x), sort(y))) return(NA_real_)
  suppressWarnings(stats::wilcox.test(x, y, exact = FALSE)$p.value)
}

#' Mean and standard deviation formatted as the tables print them.
meanSd <- function(x, digits = 4){
  sprintf(paste0("%.", digits, "f +- %.", digits, "f"), mean(x), stats::sd(x))
}

#' The proportion of runs that returned a feasible solution, as distinct from
#' the proportion that visited one at any point. The article reports both and
#' they differ: see the note on the two feasibility proportions.
returnedFeasible <- function(d) sum(d$FinalViolation <= FEASIBLE_TOLERANCE)
foundFeasible    <- function(d) sum(as.logical(d$FeasibleFound))


# ---------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------

#' Write a table to the output directory and echo it, so that a run of the
#' scripts leaves both a file to diff and a transcript to read.
emit <- function(df, outDir, name, caption){
  dir.create(outDir, showWarnings = FALSE, recursive = TRUE)
  path <- file.path(outDir, paste0(name, ".csv"))
  utils::write.csv(df, path, row.names = FALSE)
  cat("\n", caption, "\n", sep = "")
  cat(strrep("-", nchar(caption)), "\n", sep = "")
  print(df, row.names = FALSE)
  cat("  written to ", path, "\n", sep = "")
  invisible(path)
}

#' Compare a regenerated value against the one printed in the article and
#' report the discrepancy loudly. The expected values live beside the code
#' that produces them so that a change in the data cannot pass silently.
expect <- function(label, got, want, tol){
  ok <- !is.na(got) && !is.na(want) && abs(got - want) <= tol
  if(!ok){
    cat(sprintf("  MISMATCH  %-46s regenerated %-12s article %s\n",
                label, format(got, digits = 6), format(want, digits = 6)))
  }
  invisible(ok)
}

#' Compare against a value as the article prints it, at the precision it
#' prints it. `want` is the printed string, so "4.2" and "4.20" are different
#' claims and are checked differently. This is the right test for a table:
#' the question is whether the regenerated number would typeset the same way,
#' not whether it matches a rounded value to full machine precision.
expectPrinted <- function(label, got, want){
  dec <- if(grepl("\\.", want)) nchar(sub("^[^.]*\\.", "", want)) else 0
  shown <- sprintf(paste0("%.", dec, "f"), got)
  ok <- !is.na(got) && shown == want
  if(!ok){
    cat(sprintf("  MISMATCH  %-46s regenerated %-12s article %s\n",
                label, shown, want))
  }
  invisible(ok)
}

#' Compare a p-value against the article on the log scale. The article prints
#' one or two significant figures, so a value that prints as 0.001 lies
#' anywhere in [0.0005, 0.0015] and the tolerance has to admit that.
expectP <- function(label, got, want, tol = 0.2){
  if(is.na(want)){
    if(!is.na(got))
      cat(sprintf("  MISMATCH  %-46s regenerated %-12s article n/a\n",
                  label, format(got, digits = 3)))
    return(invisible(is.na(got)))
  }
  if(is.na(got)){
    cat(sprintf("  MISMATCH  %-46s regenerated n/a          article %s\n",
                label, format(want, digits = 3)))
    return(invisible(FALSE))
  }
  expect(label, log10(got), log10(want), tol)
}
