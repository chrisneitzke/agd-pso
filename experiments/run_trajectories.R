###############################################################################
#
# AGD-PSO Framework
#
# File:
#    run_trajectories.R
#
# Description:
#    Per-generation trajectories on G02, for reviewer comment 1.
#
#    The review asks us to explain how Equation (9) is expected to counter
#    premature convergence, and to assess that explanation with density and
#    feasibility trajectories. A per-run summary cannot do this: the claim is
#    about the SHAPE of the run, not its endpoint. This driver therefore
#    records, once per generation, the four quantities the explanation
#    involves:
#
#      Density           the mean GSO density that Equation (9) reads
#      MutationRate      the rate Equation (9) returns for that density
#      Diversity         mean per-coordinate standard deviation of the
#                        population, an independent measure of spread that
#                        the mutation rule does NOT consult
#      FeasibleFraction  share of the population satisfying every constraint
#
#    plus BestCommon, the running minimum of the common-penalty score, which
#    is the only quality trace comparable across generations and arms.
#
#    Six configurations are run. The 2x2 ablation under the adaptive radius,
#    which is where the mechanism is active, and the two density arms under
#    the published radius, where it is not. The two fixed-rate arms never
#    consult the radius, so they are run once rather than twice.
#
#    G02 at D = 20 is used because every run of every arm is feasible there,
#    so the feasibility trajectory is not confounded with failure to find the
#    feasible region at all, and because it is the problem on which the two
#    components separate most sharply.
#
# Usage:
#    Rscript experiments/run_trajectories.R [--out DIR] [--runs N]
#
#    --out     output directory (default: results/trajectories)
#    --runs    repeats per configuration (default: 5)
#
###############################################################################

setwd(Sys.getenv("AGDPSO_ROOT", unset = "."))

args <- if(exists("TRAJ_ARGS", inherits = TRUE)) TRAJ_ARGS else commandArgs(trailingOnly = TRUE)

getOpt <- function(flag, default){
  hit <- which(args == flag)
  if(length(hit) == 1 && length(args) > hit) args[hit + 1] else default
}

outDir       <- getOpt("--out",  "results/trajectories")
runsPerCell  <- as.integer(getOpt("--runs", "5"))
benchmarkName <- toupper(getOpt("--benchmark", "G02"))

###############################################################################
# Benchmark
#
# G02 is the only scalable problem of the suite and is taken at D = 20, the
# dimension used everywhere else in the paper. The others are fixed-dimension
# objects defined by their own files.
###############################################################################

makeBenchmark <- function(name){
  if(name == "G02") return(createG02(20))
  if(!exists(name, inherits = TRUE))
    stop(sprintf("unknown benchmark '%s'", name))
  get(name)
}

###############################################################################
# Sources
###############################################################################

source("config.R")
source("core/timers.R")
source("core/individual.R")
source("core/population.R")
source("benchmark/benchmark_interface.R")
source("benchmark/benchmark_utils.R")
source("benchmark/g01.R")
source("benchmark/g02.R")
source("benchmark/g06.R")
source("benchmark/g07.R")
source("benchmark/g08.R")
source("benchmark/g10.R")
source("algorithms/initialization.R")
source("algorithms/penalty.R")
source("algorithms/evaluation.R")
source("algorithms/gso.R")
source("algorithms/ga.R")
source("algorithms/pso.R")
source("algorithms/agdpso.R")

if(!dir.exists(outDir)) dir.create(outDir, recursive = TRUE)

outFile <- file.path(outDir, sprintf("trajectories_%s.csv", benchmarkName))

###############################################################################
# Configurations
###############################################################################

configs <- list(
  list(variant = "ga_fixed",       psoRef = FALSE, adaptive = FALSE, vision = "sd"),
  list(variant = "ga_density",     psoRef = FALSE, adaptive = TRUE,  vision = "sd"),
  list(variant = "hybrid_fixed",   psoRef = TRUE,  adaptive = FALSE, vision = "sd"),
  list(variant = "hybrid_density", psoRef = TRUE,  adaptive = TRUE,  vision = "sd"),
  # "fixed" is the code's name for the published radius rule: a fixed
  # fraction of the search-space diagonal. "sd" is the dispersion-based rule.
  list(variant = "ga_density",     psoRef = FALSE, adaptive = TRUE,  vision = "fixed"),
  list(variant = "hybrid_density", psoRef = TRUE,  adaptive = TRUE,  vision = "fixed")
)

jobs <- list()
for(cfg in configs){
  for(r in seq_len(runsPerCell)){
    jobs[[length(jobs) + 1]] <- c(cfg, list(run = r, seed = r))
  }
}

# Same discipline as run_sweep.R: shuffle so that any drift in the machine is
# spread across configurations instead of landing on one of them.
set.seed(20261208)
jobs <- jobs[sample(length(jobs))]

cat(sprintf("%s trajectories: %d configurations x %d runs = %d jobs\n",
            benchmarkName, length(configs), runsPerCell, length(jobs)))

###############################################################################
# Checkpointing: a rerun skips what is already on disk
###############################################################################

jobKey <- function(job){
  paste(job$variant, job$vision, job$run, sep = "|")
}

done <- character(0)
if(file.exists(outFile)){
  previous <- utils::read.csv(outFile, stringsAsFactors = FALSE)
  if(nrow(previous) > 0){
    done <- unique(paste(previous$Variant, previous$VisionMode,
                         previous$Run, sep = "|"))
    cat(sprintf("resuming: %d job(s) already recorded\n", length(done)))
  }
}

###############################################################################
# Running one job
###############################################################################

runJob <- function(job){

  benchmark <- makeBenchmark(benchmarkName)

  assign("USE_PSO_REFINEMENT",    job$psoRef,   envir = globalenv())
  assign("USE_ADAPTIVE_MUTATION", job$adaptive, envir = globalenv())
  assign("ELITISM_MODE",          "penalized",  envir = globalenv())
  assign("VISION_RADIUS_MODE",    job$vision,   envir = globalenv())

  timerEnable(FALSE)

  set.seed(job$seed)

  population <-
    optimizeAGDPSO(
      benchmark      = benchmark,
      populationSize = POP_SIZE,
      maxNFE         = 100000
    )

  # The history vectors are appended once per call to evaluatePopulation: once
  # for the initial evaluation and once per generation thereafter. Truncating
  # to the shortest guards against an off-by-one if a run stops mid-generation
  # on the evaluation budget.
  traces <- list(
    Density          = population$historyDensity,
    MutationRate     = population$historyMutationRate,
    Diversity        = population$historyDiversity,
    FeasibleFraction = population$historyFeasible,
    MeanViolation    = population$historyViolation,
    BestCommon       = population$historyBestCommon
  )

  n <- min(vapply(traces, length, integer(1)))

  if(n == 0){
    stop(sprintf("no history recorded for %s", jobKey(job)))
  }

  data.frame(
    Benchmark        = benchmarkName,
    Variant          = job$variant,
    VisionMode       = job$vision,
    PSORefinement    = job$psoRef,
    AdaptiveMutation = job$adaptive,
    Run              = job$run,
    Seed             = job$seed,
    Generation       = seq_len(n) - 1L,
    Density          = traces$Density[seq_len(n)],
    MutationRate     = traces$MutationRate[seq_len(n)],
    Diversity        = traces$Diversity[seq_len(n)],
    FeasibleFraction = traces$FeasibleFraction[seq_len(n)],
    MeanViolation    = traces$MeanViolation[seq_len(n)],
    BestCommon       = traces$BestCommon[seq_len(n)],
    stringsAsFactors = FALSE
  )
}

###############################################################################
# Main loop
###############################################################################

started <- Sys.time()

for(i in seq_along(jobs)){

  job <- jobs[[i]]
  key <- jobKey(job)

  if(key %in% done){
    cat(sprintf("[%2d/%2d] skip %s\n", i, length(jobs), key))
    next
  }

  t0 <- Sys.time()

  rows <- runJob(job)

  utils::write.table(
    rows, outFile,
    sep = ",", row.names = FALSE,
    col.names = !file.exists(outFile),
    append = file.exists(outFile)
  )

  cat(sprintf("[%2d/%2d] %-32s %5d generations  %6.1f s\n",
              i, length(jobs), key, nrow(rows),
              as.numeric(difftime(Sys.time(), t0, units = "secs"))))

  flush.console()
}

cat(sprintf("\ndone in %.1f min -> %s\n",
            as.numeric(difftime(Sys.time(), started, units = "mins")),
            outFile))
