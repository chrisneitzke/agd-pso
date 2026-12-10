###############################################################################
#
# AGD-PSO Framework
#
# File:
#    probe_vision_radius.R
#
# Description:
#    Ten-minute probe. Runs AGD-PSO on one benchmark under each vision
#    radius mode and reports how often the adaptive mutation rate leaves its
#    floor. Answers one question before any long sweep is started: does the
#    density indicator resolve at all?
#
# Usage:
#    Rscript experiments/probe_vision_radius.R [benchmark] [runs] [maxNFE]
#
#    Defaults: G06, 5 runs, 20000 evaluations.
#
###############################################################################

args <- commandArgs(trailingOnly = TRUE)

benchmarkName <- if(length(args) >= 1) args[1] else "G06"
runs          <- if(length(args) >= 2) as.integer(args[2]) else 5L
probeNFE      <- if(length(args) >= 3) as.integer(args[3]) else 20000L

###############################################################################
# Load framework
#
# Run from the repository root, or set AGDPSO_ROOT to it.
###############################################################################

setwd(Sys.getenv("AGDPSO_ROOT", unset = "."))

source("config.R")
source("core/timers.R")
source("core/individual.R")
source("core/population.R")
source("benchmark/benchmark_interface.R")
source("benchmark/benchmark_utils.R")
source("benchmark/g01.R")
source("benchmark/g06.R")
source("benchmark/g10.R")
source("algorithms/initialization.R")
source("algorithms/penalty.R")
source("algorithms/evaluation.R")
source("algorithms/gso.R")
source("algorithms/ga.R")
source("algorithms/pso.R")
source("algorithms/agdpso.R")

benchmarks <- list(G01 = G01, G06 = G06, G10 = G10)

benchmark <- benchmarks[[benchmarkName]]

if(is.null(benchmark)){
  stop(sprintf("Unknown benchmark '%s'", benchmarkName))
}

###############################################################################
# Probe
###############################################################################

modes <- c("fixed", "quantile", "sd")

cat(sprintf("Probe on %s: %d runs of %d evaluations each\n\n",
            benchmarkName, runs, probeNFE))

results <- list()

for(mode in modes){

  assign("VISION_RADIUS_MODE", mode, envir = globalenv())

  atFloor <- numeric(0)
  atCeil  <- numeric(0)
  sdMut   <- numeric(0)
  meanMut <- numeric(0)
  meanRad <- numeric(0)

  for(r in seq_len(runs)){

    set.seed(r)

    population <-
      optimizeAGDPSO(
        benchmark      = benchmark,
        populationSize = POP_SIZE,
        maxNFE         = probeNFE
      )

    rates <- population$historyMutationRate

    atFloor <- c(atFloor,
                 mean(rates <= MUTATION_MIN + 1e-9))

    atCeil  <- c(atCeil,
                 mean(rates >= MUTATION_MAX - 1e-9))

    sdMut   <- c(sdMut, stats::sd(rates))

    meanMut <- c(meanMut, mean(rates))

    meanRad <- c(meanRad,
                 if(is.null(population$visionRadius)) NA
                 else population$visionRadius)

  }

  results[[mode]] <- data.frame(
    Mode      = mode,
    AtFloor   = sprintf("%.1f%%", 100 * mean(atFloor)),
    AtCeiling = sprintf("%.1f%%", 100 * mean(atCeil)),
    MeanRate  = sprintf("%.5f", mean(meanMut)),
    SDRate    = sprintf("%.5f", mean(sdMut)),
    stringsAsFactors = FALSE
  )

}

report <- do.call(rbind, results)

rownames(report) <- NULL

print(report, right = FALSE)

cat("\nMUTATION_MIN =", MUTATION_MIN, " MUTATION_MAX =", MUTATION_MAX, "\n")

cat("\nReading: a mode is uninformative when it is pinned, at either end.\n")
cat("AtFloor near 100% means the indicator reads 'always crowded'; AtCeiling\n")
cat("near 100% means 'always sparse'. What a working indicator looks like is\n")
cat("a mutation rate that moves: SDRate well above zero.\n")
