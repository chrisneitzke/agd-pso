#!/usr/bin/env Rscript
###############################################################################
#
# AGD-PSO Framework
#
# File:
#    reproduce/run_all.R
#
# Description:
#    Rebuilds the tables and figures of the article from the released per-run
#    data. This script does not run the optimizer and does not need it: it
#    reads CSV files and writes CSV files and PDF figures.
#
#    To re-run and re-time the optimization instead, use RODAR_E1.R,
#    RODAR_E2.R, RODAR_E3.R or experiments/run_sweep.R. Those produce the data
#    that this script consumes, take hours, and will not reproduce the timing
#    constants on a different machine.
#
# Usage:
#    Rscript reproduce/run_all.R --data <dir> [--out <dir>] [--only tables|figures]
#
#    --data  directory holding the released per-run CSV files (required)
#    --out   where to write; default reproduce/output
#    --only  restrict to tables or to figures; default both
#
###############################################################################

args <- commandArgs(trailingOnly = TRUE)

getOpt <- function(flag, default = NULL){
  i <- match(flag, args)
  if(is.na(i)) return(default)
  if(i == length(args)) stop("missing value after ", flag)
  args[[i + 1]]
}

dataDir <- getOpt("--data")
outDir  <- getOpt("--out", file.path("reproduce", "output"))
only    <- getOpt("--only", "both")

if(is.null(dataDir)){
  cat("Usage: Rscript reproduce/run_all.R --data <dir> [--out <dir>] [--only tables|figures]\n\n")
  cat("  --data must point at the directory holding the released per-run CSV\n")
  cat("  files. The repository does not carry them; they are published as a\n")
  cat("  separate data package.\n")
  quit(status = 2)
}

if(!dir.exists(dataDir)) stop("no such data directory: ", dataDir)

# Resolve the sibling scripts against this file's own location, so that the
# command works from any working directory and not only from the repository
# root.
scriptDir <- local({
  full <- commandArgs(trailingOnly = FALSE)
  arg  <- full[startsWith(full, "--file=")]
  if(length(arg) == 1) dirname(normalizePath(sub("^--file=", "", arg[1])))
  else getwd()
})

here <- function(f){
  cand <- c(file.path(scriptDir, f), file.path("reproduce", f), f)
  hit  <- cand[file.exists(cand)]
  if(length(hit) == 0) stop("cannot find ", f, " next to ", scriptDir)
  hit[1]
}

source(here("common.R"))

dir.create(outDir, showWarnings = FALSE, recursive = TRUE)

cat("AGD-PSO: regenerating from released per-run data\n")
cat("  data: ", normalizePath(dataDir), "\n", sep = "")
cat("  out:  ", normalizePath(outDir, mustWork = FALSE), "\n", sep = "")
cat("  R:    ", R.version.string, "\n", sep = "")
cat("\nA line beginning MISMATCH means the regenerated value and the value\n")
cat("printed in the article disagree. Silence means they agree.\n")

if(only %in% c("both", "tables")){
  source(here("tables.R"))
  table3(dataDir, outDir)
  table4(dataDir, outDir)
  table5(dataDir, outDir)
  table6(dataDir, outDir)
  table7(dataDir, outDir)
  table8(dataDir, outDir)
  table9(dataDir, outDir)
  tableS3(dataDir, outDir)
  tableS4(dataDir, outDir)
  tableS5(dataDir, outDir)
}

if(only %in% c("both", "figures")){
  source(here("figures.R"))
  figure1(dataDir, outDir)
  figure2(dataDir, outDir)
}

cat("\nDone.\n")
