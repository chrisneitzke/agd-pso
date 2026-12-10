###############################################################################
#
# AGD-PSO Framework
#
# File:
#    run_sweep.R
#
# Description:
#    Driver for the revision experiments (E0 to E3 and E5 to E11).
#
#    Four properties matter here and none of them is optional:
#
#    1. INTERLEAVED, RANDOMISED ORDER. Jobs are shuffled with a fixed seed
#       before running. If all the GA runs went first and all the AGD-PSO
#       runs last, any drift in the machine over the session would land on
#       the algorithms unequally and would be read as a cost difference.
#       Shuffling turns drift into noise that averages out over repeats.
#
#    2. DRIFT PROBES. One reference configuration is run at the start, at
#       the middle and at the end of the sweep. If the last is materially
#       slower than the first, the environment was not stable and the
#       timings cannot be trusted.
#
#    3. CHECKPOINTING. Every job is appended to the results CSV as soon as
#       it finishes, and a rerun skips jobs already present. A crash in hour
#       six costs hour six, not the five before it.
#
#    4. ENVIRONMENT CAPTURE. The CPU actually allocated, the R version and
#       the session start and end are written beside the results. On a cloud
#       VM the allocated hardware is not known in advance and is not stable
#       between sessions, so it is recorded rather than assumed.
#
# Usage:
#    Rscript experiments/run_sweep.R <sweep> [--out DIR] [--runs N]
#
#    <sweep>   E0 | E1 | E2 | E3 | E5 | E6 | E7 | E8 | E9 | E10 | E11
#    --out     output directory (default: results/sweeps)
#    --runs    repeats per configuration (default: 31)
#    --benchmarks  E2 only: comma-separated problems (default: G06)
#
# Examples:
#    Rscript experiments/run_sweep.R E1
#    Rscript experiments/run_sweep.R E5 --runs 31 --out results/sweeps
#
###############################################################################

setwd(Sys.getenv("AGDPSO_ROOT", unset = "."))

###############################################################################
# Arguments
###############################################################################

# Aceita argumentos de duas formas: pela linha de comando (Rscript) ou pela
# variavel SWEEP_ARGS definida antes do source (RStudio, botao Source).
args <- if(exists("SWEEP_ARGS", inherits = TRUE)) SWEEP_ARGS else commandArgs(trailingOnly = TRUE)

if(length(args) < 1){
  stop("usage: Rscript experiments/run_sweep.R <E0|E1|E2|E3|E5|...|E11> [--out DIR] [--runs N]")
}

sweepName <- toupper(args[1])

getOpt <- function(flag, default){
  hit <- which(args == flag)
  if(length(hit) == 1 && length(args) > hit) args[hit + 1] else default
}

outputDir <- getOpt("--out", "results/sweeps")

runsPerConfig <- as.integer(getOpt("--runs", "31"))

###############################################################################
# Load framework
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
source("benchmark/g09.R")
source("benchmark/g10.R")
source("benchmark/g12.R")
source("algorithms/initialization.R")
source("algorithms/penalty.R")
source("algorithms/evaluation.R")
source("algorithms/gso.R")
source("algorithms/ga.R")
source("algorithms/pso.R")
source("algorithms/agdpso.R")

dir.create(outputDir, recursive = TRUE, showWarnings = FALSE)

###############################################################################
# Environment capture
###############################################################################

captureEnvironment <- function(label){

  # Windows (the machine of the published runs) has no lscpu; Linux and
  # macOS do not have PowerShell. Try each in turn and keep what answers.
  probe <- function(cmd, pattern, strip){
    tryCatch({
      info <- suppressWarnings(system(cmd, intern = TRUE, ignore.stderr = TRUE))
      line <- grep(pattern, info, value = TRUE)
      if(length(line) > 0) trimws(sub(strip, "", line[1])) else NA_character_
    }, error = function(e) NA_character_)
  }

  win <- .Platform$OS.type == "windows"

  cpuModel <- if(win){
    v <- probe('powershell -NoProfile -Command "(Get-CimInstance Win32_Processor).Name"',
               "[A-Za-z]", "^$")
    if(is.na(v)) Sys.getenv("PROCESSOR_IDENTIFIER", unset = NA_character_) else v
  } else {
    v <- probe("lscpu", "^Model name:", "^Model name:")
    if(is.na(v)) probe("sysctl -n machdep.cpu.brand_string", ".", "^$") else v
  }

  cores <- if(win){
    v <- Sys.getenv("NUMBER_OF_PROCESSORS", unset = "")
    if(nzchar(v)) v else NA_character_
  } else {
    probe("lscpu", "^CPU\\(s\\):", "^CPU\\(s\\):")
  }

  data.frame(
    Label     = label,
    Timestamp = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
    CPUModel  = cpuModel,
    CPUs      = cores,
    OS        = paste(Sys.info()[["sysname"]], Sys.info()[["release"]]),
    RVersion  = R.version.string,
    Platform  = R.version$platform,
    Hostname  = Sys.info()[["nodename"]],
    stringsAsFactors = FALSE
  )

}

environmentFile <- file.path(outputDir, sprintf("%s_environment.csv", sweepName))

writeEnvironment <- function(label){
  row <- captureEnvironment(label)
  write.table(row, environmentFile, sep = ",", row.names = FALSE,
              col.names = !file.exists(environmentFile),
              append = file.exists(environmentFile), qmethod = "double")
}

###############################################################################
# Job lists
#
# Every job is one run: a benchmark, an algorithm, a configuration and a
# repeat index. The repeat index is also the seed, as in the published runs.
###############################################################################

benchmarkFor <- function(name, dimension = NA){
  if(name == "G02") return(createG02(dimension))
  get(name)
}

baseJob <- function(){
  list(
    benchmark = "G06", algorithm = "AGDPSO", variant = "published",
    N = POP_SIZE, D = NA, maxNFE = MAX_NFE, generations = NA,
    psoRefinement = TRUE, adaptiveMutation = TRUE, elitism = "penalized",
    visionMode = VISION_RADIUS_MODE, timing = TRUE
  )
}

expand <- function(...) {
  grid <- expand.grid(..., stringsAsFactors = FALSE, KEEP.OUT.ATTRS = FALSE)
  lapply(seq_len(nrow(grid)), function(i) as.list(grid[i, , drop = FALSE]))
}

buildJobs <- function(sweep){

  jobs <- list()

  add <- function(overrides, runs){
    for(r in seq_len(runs)){
      job <- modifyList(baseJob(), overrides)
      job$run  <- r
      job$seed <- r
      jobs[[length(jobs) + 1]] <<- job
    }
  }

  if(sweep == "E0"){
    # The published configuration, re-run with the corrected best-solution
    # bookkeeping: this is the paper's main results table. All three
    # algorithms, the three benchmarks of the paper, the published
    # population size and evaluation budget.
    for(bm in c("G01", "G06", "G10")){
      for(alg in c("GA", "PSO", "AGDPSO")){
        add(list(benchmark = bm, algorithm = alg, N = POP_SIZE,
                 maxNFE = 100000, timing = TRUE), runsPerConfig)
      }
    }
  }

  else if(sweep == "E1"){
    # Population size at a fixed evaluation budget.
    # Corollary 4.9 predicts the AGD-PSO / GA runtime ratio grows linearly
    # with N: the AGD-PSO bound carries N, the GA bound does not.
    for(bm in c("G01", "G06", "G10")){
      for(alg in c("GA", "PSO", "AGDPSO")){
        for(n in c(25, 50, 100, 200, 400)){
          add(list(benchmark = bm, algorithm = alg, N = n,
                   maxNFE = 100000, timing = TRUE), runsPerConfig)
        }
      }
    }
  }

  else if(sweep == "E2"){
    # Population size at a fixed generation count: the quadratic term of
    # Theorem 4.8 appears without the cancellation a fixed budget produces.
    #
    # The default, G06, reproduces the sweep reported in the article. Pass
    # --benchmarks to extend it to other problems, comma separated.
    #
    # Why it matters which problem: the population size at which the
    # quadratic term overtakes the rest scales as C_f / D. G06 has D = 2 and
    # places that crossover far beyond the largest N swept here, so the
    # quadratic term is never the dominant cost in the measured window. A
    # problem of higher dimension places it inside the window, which tests
    # the model instead of extrapolating it.
    benchNames <- trimws(strsplit(getOpt("--benchmarks", "G06"), ",")[[1]])
    for(bm in benchNames){
      dimFor <- if(bm == "G02") 20 else NA
      for(alg in c("GA", "PSO", "AGDPSO")){
        for(n in c(25, 50, 100, 200, 400)){
          add(list(benchmark = bm, algorithm = alg, D = dimFor, N = n,
                   generations = 999, maxNFE = n * 1000, timing = TRUE),
              runsPerConfig)
        }
      }
    }
  }

  else if(sweep == "E3"){
    # Dimension on a scalable problem. G02 keeps M = 2 and one objective
    # structure as D grows, so D is not confounded with C_f or M.
    for(alg in c("GA", "PSO", "AGDPSO")){
      for(d in c(5, 10, 20, 40, 60)){
        add(list(benchmark = "G02", algorithm = alg, D = d,
                 maxNFE = 100000, timing = TRUE), runsPerConfig)
      }
    }
  }

  else if(sweep == "E5"){
    # 2x2 ablation: PSO refinement on/off against adaptive mutation
    # on/off, everything else held.
    variants <- list(
      list(variant = "ga_fixed",      psoRefinement = FALSE, adaptiveMutation = FALSE),
      list(variant = "ga_density",    psoRefinement = FALSE, adaptiveMutation = TRUE),
      list(variant = "hybrid_fixed",  psoRefinement = TRUE,  adaptiveMutation = FALSE),
      list(variant = "hybrid_density",psoRefinement = TRUE,  adaptiveMutation = TRUE)
    )
    for(bm in c("G01", "G06", "G10")){
      for(v in variants){
        add(c(list(benchmark = bm, algorithm = "AGDPSO", maxNFE = 100000), v),
            runsPerConfig)
      }
    }
  }

  else if(sweep == "E6"){
    # The variant whose elitism satisfies the hypothesis of the convergence
    # theorem, against the published rule.
    for(bm in c("G01", "G06", "G10")){
      for(mode in c("penalized", "feasibility")){
        add(list(benchmark = bm, algorithm = "AGDPSO", elitism = mode,
                 variant = paste0("elitism_", mode), maxNFE = 100000),
            runsPerConfig)
      }
    }
  }

  else if(sweep == "E7"){
    # The remaining inequality-only problems of the suite.
    for(bm in c("G02")){
      for(alg in c("GA", "PSO", "AGDPSO")){
        add(list(benchmark = bm, algorithm = alg, D = 20,
                 maxNFE = 100000), runsPerConfig)
      }
    }
  }

  else if(sweep == "E8"){
    # The 2x2 component ablation of E5, on G02 at D = 20, the problem that
    # E7 adds to the suite.
    variants <- list(
      list(variant = "ga_fixed",      psoRefinement = FALSE, adaptiveMutation = FALSE),
      list(variant = "ga_density",    psoRefinement = FALSE, adaptiveMutation = TRUE),
      list(variant = "hybrid_fixed",  psoRefinement = TRUE,  adaptiveMutation = FALSE),
      list(variant = "hybrid_density",psoRefinement = TRUE,  adaptiveMutation = TRUE)
    )
    for(v in variants){
      add(c(list(benchmark = "G02", algorithm = "AGDPSO", D = 20,
                 maxNFE = 100000), v),
          runsPerConfig)
    }
  }

  else if(sweep == "E9"){
    # The three benchmarks added in revision, across all three campaigns.
    #
    # They were chosen to break the confounds in the original set, where the
    # single problem with an accessible feasible region, G02, was also the
    # only multimodal one and the only one at D = 20:
    #
    #   G08  rho =  0.8560%   D =  2   nonlinear   restricted, multimodal
    #   G07  rho =  0.0003%   D = 10   quadratic   smaller rho than G10
    #
    # G08 supplies the restricted-multimodal cell; G07 is the control for
    # whether the failure on G10 follows from the size of the feasible
    # region or from its structure.
    #
    # The remaining cell, accessible and unimodal, is left empty. G04
    # (rho = 51.1230%, D = 5) would have filled it, but its optimum lies on
    # the box boundary in three coordinates, so the sufficient condition used
    # to discharge the positive-volume assumption would have to be restated
    # to admit active bounds. That is a change to the theory, and it was not
    # made.

    newBenchmarks <- c("G07", "G08")

    # main comparison
    for(bm in newBenchmarks){
      for(alg in c("GA", "PSO", "AGDPSO")){
        add(list(benchmark = bm, algorithm = alg, N = POP_SIZE,
                 maxNFE = 100000, timing = TRUE), runsPerConfig)
      }
    }

    # component ablation
    variants <- list(
      list(variant = "ga_fixed",      psoRefinement = FALSE, adaptiveMutation = FALSE),
      list(variant = "ga_density",    psoRefinement = FALSE, adaptiveMutation = TRUE),
      list(variant = "hybrid_fixed",  psoRefinement = TRUE,  adaptiveMutation = FALSE),
      list(variant = "hybrid_density",psoRefinement = TRUE,  adaptiveMutation = TRUE)
    )
    for(bm in newBenchmarks){
      for(v in variants){
        add(c(list(benchmark = bm, algorithm = "AGDPSO", maxNFE = 100000), v),
            runsPerConfig)
      }
    }

    # elitism rule
    for(bm in newBenchmarks){
      for(mode in c("penalized", "feasibility")){
        add(list(benchmark = bm, algorithm = "AGDPSO", elitism = mode,
                 variant = paste0("elitism_", mode), maxNFE = 100000),
            runsPerConfig)
      }
    }
  }

  else if(sweep == "E10"){
    # The remaining inequality-constrained problems of G01 to G13.
    #
    # The review asks why problems meeting the inequality-only rule were left
    # out. With G02, G07 and G08 already covered by E9, these three complete
    # the set, so no selection remains to justify:
    #
    #   G12  rho =  4.7797%   D = 3   quadratic, disjoint feasible region
    #   G09  rho =  0.5121%   D = 7   polynomial
    #
    # G04 is NOT included. Its optimum lies on the boundary of the search box
    # in three coordinates, so neither route the paper uses to discharge the
    # positive-volume assumption is available for it: the feasible region is
    # not convex, and the MFCQ lemma requires an interior optimum. Every
    # problem in the suite satisfies that assumption, and G04 is the only
    # inequality-constrained problem of G01 to G13 that does not.

    newBenchmarks <- c("G09", "G12")

    for(bm in newBenchmarks){
      for(alg in c("GA", "PSO", "AGDPSO")){
        add(list(benchmark = bm, algorithm = alg, N = POP_SIZE,
                 maxNFE = 100000, timing = TRUE), runsPerConfig)
      }
    }

    variants <- list(
      list(variant = "ga_fixed",      psoRefinement = FALSE, adaptiveMutation = FALSE),
      list(variant = "ga_density",    psoRefinement = FALSE, adaptiveMutation = TRUE),
      list(variant = "hybrid_fixed",  psoRefinement = TRUE,  adaptiveMutation = FALSE),
      list(variant = "hybrid_density",psoRefinement = TRUE,  adaptiveMutation = TRUE)
    )
    for(bm in newBenchmarks){
      for(v in variants){
        add(c(list(benchmark = bm, algorithm = "AGDPSO", maxNFE = 100000), v),
            runsPerConfig)
      }
    }

    for(bm in newBenchmarks){
      for(mode in c("penalized", "feasibility")){
        add(list(benchmark = bm, algorithm = "AGDPSO", elitism = mode,
                 variant = paste0("elitism_", mode), maxNFE = 100000),
            runsPerConfig)
      }
    }
  }

  else if(sweep == "E11"){
    # Equal elapsed-time comparison, for reviewer comment 2.
    #
    # Everywhere else the three algorithms receive the same number of
    # objective evaluations, which is the right control for solution quality
    # per evaluation but says nothing about whether the extra work AGD-PSO
    # does is repaid in the same wall-clock time. Here the budgets are scaled
    # instead, so that the three arms consume the same expected time: with
    # AGD-PSO at 1e5 evaluations, GA and PSO receive 1e5 times the ratio of
    # their per-evaluation cost to AGD-PSO's.
    #
    # The ratios are not taken from an earlier session. runCalibration below
    # measures them on the machine that will run the sweep, because they are
    # the one quantity here that a different processor could change, and a
    # ratio measured within a session is immune to the drift between sessions.
    #
    # Both halves of the reviewer's request are covered: quality at equal time
    # from the scaled budgets, and time to reach a feasible objective within
    # TARGET_GAP of the known optimum from the TargetNFE and TargetTime
    # columns, which are NA on runs that never reach it.

    allBenchmarks <- c("G01", "G02", "G06", "G07", "G08", "G09", "G10", "G12")

    cat("calibrating per-evaluation cost on this machine\n")

    budgets <- list()

    dimOf <- function(bm) if(bm == "G02") 20 else NA

    for(bm in allBenchmarks){

      secondsPerNFE <- c()

      for(alg in c("GA", "PSO", "AGDPSO")){

        t <- c()

        for(r in 1:3){
          job <- modifyList(baseJob(),
                            list(benchmark = bm, algorithm = alg,
                                 D = dimOf(bm), maxNFE = 20000,
                                 variant = "calibration", timing = FALSE,
                                 seed = 900 + r, run = r))
          t0 <- Sys.time()
          invisible(runJob(job))
          t <- c(t, as.numeric(difftime(Sys.time(), t0, units = "secs")))
        }

        secondsPerNFE[alg] <- median(t) / 20000
      }

      ref <- secondsPerNFE[["AGDPSO"]]

      budgets[[bm]] <- list(
        GA     = round(100000 * ref / secondsPerNFE[["GA"]],  -2),
        PSO    = round(100000 * ref / secondsPerNFE[["PSO"]], -2),
        AGDPSO = 100000
      )

      cat(sprintf("  %s: GA %.2fx -> %d NFE | PSO %.2fx -> %d NFE | AGDPSO 100000\n",
                  bm,
                  ref / secondsPerNFE[["GA"]],  budgets[[bm]]$GA,
                  ref / secondsPerNFE[["PSO"]], budgets[[bm]]$PSO))
    }

    cat("\n")

    for(bm in allBenchmarks){
      for(alg in c("GA", "PSO", "AGDPSO")){
        add(list(benchmark = bm, algorithm = alg, N = POP_SIZE,
                 D = dimOf(bm), maxNFE = budgets[[bm]][[alg]],
                 timing = TRUE, variant = "equaltime"), runsPerConfig)
      }
    }
  }

  else {
    stop(sprintf("Unknown sweep '%s'", sweep))
  }

  jobs

}

###############################################################################
# One key per job, written into the results so that a resumed sweep compares
# like with like. Deriving the key again from the stored columns invites the
# two definitions to drift apart, which is how a resume silently reruns
# everything.
###############################################################################

jobKey <- function(job){
  paste(job$benchmark, job$algorithm, job$variant, job$N,
        if(is.na(job$D)) "-" else job$D, job$maxNFE, job$elitism, job$run,
        sep = "|")
}

###############################################################################
# Running one job
###############################################################################

optimizers <- list(GA = "optimizeGA", PSO = "optimizePSO", AGDPSO = "optimizeAGDPSO")

runJob <- function(job){

  benchmark <- benchmarkFor(job$benchmark, job$D)

  assign("USE_PSO_REFINEMENT",    isTRUE(job$psoRefinement),    envir = globalenv())
  assign("USE_ADAPTIVE_MUTATION", isTRUE(job$adaptiveMutation), envir = globalenv())
  assign("ELITISM_MODE",          job$elitism,                  envir = globalenv())
  assign("VISION_RADIUS_MODE",    job$visionMode,               envir = globalenv())

  timerEnable(isTRUE(job$timing))

  optimizer <- get(optimizers[[job$algorithm]])

  set.seed(job$seed)

  started <- Sys.time()

  population <-
    optimizer(
      benchmark      = benchmark,
      populationSize = job$N,
      maxNFE         = job$maxNFE
    )

  elapsed <- as.numeric(difftime(Sys.time(), started, units = "secs"))

  stages <- timerReport()

  stageSeconds <- function(name){
    hit <- stages$Seconds[stages$Stage == name]
    if(length(hit) == 1) hit else NA_real_
  }

  counters <- counterReport()

  distanceEvaluations <-
    if(nrow(counters) > 0 && "distanceEvaluations" %in% counters$Counter){
      counters$Value[counters$Counter == "distanceEvaluations"]
    } else NA_real_

  timerEnable(FALSE)

  feasibleObjective <-
    if(is.null(population$globalBestFeasibleObjective)) NA_real_
    else population$globalBestFeasibleObjective

  data.frame(
    Sweep            = sweepName,
    JobKey           = jobKey(job),
    Benchmark        = job$benchmark,
    Dimension        = if(is.na(job$D)) benchmark$dimension else job$D,
    Algorithm        = job$algorithm,
    Variant          = job$variant,
    N                = job$N,
    MaxNFE           = job$maxNFE,
    Elitism          = job$elitism,
    VisionMode       = job$visionMode,
    PSORefinement    = isTRUE(job$psoRefinement),
    AdaptiveMutation = isTRUE(job$adaptiveMutation),
    Run              = job$run,
    Seed             = job$seed,
    TimeSeconds      = elapsed,
    TimeDiversity    = stageSeconds("diversity"),
    TimeVariation    = stageSeconds("variation"),
    TimeEvaluation   = stageSeconds("evaluation"),
    DistanceEvals    = distanceEvaluations,
    Generations      = population$generation,
    NFE              = population$nfe,
    FeasibleFound    = !is.na(feasibleObjective),
    FeasibleObjective = feasibleObjective,
    FeasibleNFE      = population$globalBestFeasibleNFE,
    TargetNFE        = population$targetNFE,
    TargetTime       = population$targetTime,
    FitnessCommon    = if(is.null(population$globalBestCommonFitness)) NA_real_
                       else population$globalBestCommonFitness,
    FitnessEvolving  = population$globalBestFitness,
    FinalViolation   = if(is.null(population$globalBest)) NA_real_
                       else population$globalBest$violation,
    MeanMutationRate = mean(population$historyMutationRate),
    FinalDiversity   = if(length(population$historyDiversity) > 0)
                         utils::tail(population$historyDiversity, 1) else NA_real_,
    Timestamp        = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
    stringsAsFactors = FALSE
  )

}

###############################################################################
# Sweep
###############################################################################

jobs <- buildJobs(sweepName)

###############################################################################
# Interleave: shuffle with a fixed seed, recorded so the order can be
# reproduced exactly.
###############################################################################

SHUFFLE_SEED <- 20261207

set.seed(SHUFFLE_SEED)

jobs <- jobs[sample(length(jobs))]

###############################################################################
# Drift probes at the start, middle and end
###############################################################################

driftJob <- function(tag){
  job <- modifyList(baseJob(),
                    list(benchmark = "G06", algorithm = "AGDPSO",
                         variant = paste0("drift_", tag), N = 100,
                         maxNFE = 20000, timing = TRUE))
  job$run  <- 0
  job$seed <- 99
  job
}

middle <- max(1, floor(length(jobs) / 2))

jobs <- c(list(driftJob("start")),
          jobs[seq_len(middle)],
          list(driftJob("middle")),
          if(middle < length(jobs)) jobs[(middle + 1):length(jobs)] else list(),
          list(driftJob("end")))

###############################################################################
# Resume
###############################################################################

resultsFile <- file.path(outputDir, sprintf("%s_results.csv", sweepName))

done <- character(0)

if(file.exists(resultsFile)){
  previous <- utils::read.csv(resultsFile, stringsAsFactors = FALSE)
  if(nrow(previous) > 0 && "JobKey" %in% names(previous)){
    done <- previous$JobKey
  }
}

# Drift probes are never skipped: a resumed sweep is a new session, and its
# stability has to be measured again rather than inherited.
pending <- Filter(
  function(job) grepl("^drift_", job$variant) || !(jobKey(job) %in% done),
  jobs
)

cat(sprintf("Sweep %s\n", sweepName))
cat(sprintf("  jobs total   : %d\n", length(jobs)))
cat(sprintf("  already done : %d\n", length(jobs) - length(pending)))
cat(sprintf("  to run       : %d\n", length(pending)))
cat(sprintf("  shuffle seed : %d\n", SHUFFLE_SEED))
cat(sprintf("  output       : %s\n\n", resultsFile))

if(length(pending) == 0){
  cat("Nothing to do.\n")
  quit(status = 0)
}

writeEnvironment("start")

started <- Sys.time()

for(index in seq_along(pending)){

  job <- pending[[index]]

  row <- runJob(job)

  write.table(row, resultsFile, sep = ",", row.names = FALSE,
              col.names = !file.exists(resultsFile),
              append = file.exists(resultsFile), qmethod = "double")

  elapsedTotal <- as.numeric(difftime(Sys.time(), started, units = "mins"))

  remaining <- (elapsedTotal / index) * (length(pending) - index)

  cat(sprintf("[%d/%d] %-6s %-7s %-15s N=%-4d D=%-3s %7.2fs  | elapsed %.0fm, eta %.0fm\n",
              index, length(pending), job$benchmark, job$algorithm,
              job$variant, job$N,
              if(is.na(job$D)) "-" else as.character(job$D),
              row$TimeSeconds, elapsedTotal, remaining))

}

writeEnvironment("end")

###############################################################################
# Drift report
###############################################################################

final <- utils::read.csv(resultsFile, stringsAsFactors = FALSE)

drift <- final[grepl("^drift_", final$Variant), c("Variant", "TimeSeconds")]

if(nrow(drift) >= 2){

  cat("\nDrift probes (identical configuration, run at three points):\n")
  print(drift, row.names = FALSE)

  first <- drift$TimeSeconds[1]
  last  <- drift$TimeSeconds[nrow(drift)]

  change <- 100 * (last - first) / first

  cat(sprintf("\n  start to end: %+.1f%%\n", change))

  if(abs(change) > 10){
    cat("  WARNING: the environment moved by more than 10%. The timings in\n")
    cat("  this sweep should not be reported. Rerun in shorter sessions, or\n")
    cat("  on a machine whose clock speed is stable.\n")
  } else {
    cat("  Within 10%: the environment held steady over the sweep.\n")
  }

}

cat(sprintf("\nDone. %d rows in %s\n", nrow(final), resultsFile))
