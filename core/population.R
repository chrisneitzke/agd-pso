###############################################################################
#
# AGD-PSO Framework
#
# File:
#    population.R
#
# Description:
#    Defines the Population data structure.
#
# Author:
#    Christiano Anderson Neitzke
#
# Version:
#    0.1
#
###############################################################################

###############################################################################
# Creates a new population.
###############################################################################

createPopulation <- function(popSize,
                             dimension,
                             benchmark = NULL){

    individuals <- vector("list", popSize)

    for(i in seq_len(popSize)){
        individuals[[i]] <- createIndividual(dimension)
    }

    population <- list(
      
      individuals = individuals,
      
      generation = 0,
      
      nfe = 0,
      
      best = NULL,
      
      bestFitness = Inf,
      
      globalBest = NULL,

      globalBestFitness = Inf,

      # Records that do not move with lambda(n), so they stay comparable
      # across algorithms and runs. See updateComparableBests().

      globalBestFeasible = NULL,

      globalBestFeasibleObjective = NULL,

      globalBestFeasibleNFE = NA,

      # Time-to-target instrumentation, added for the revision. The target is
      # a feasible solution within TARGET_GAP of the known optimum; both the
      # evaluation counter and the elapsed wall-clock time at which it was
      # first attained are recorded, and both stay NA on a run that never
      # reaches it, which is the censoring the review asks to be accounted for.
      targetNFE = NA_real_,

      targetTime = NA_real_,

      runStartTime = NULL,

      # the benchmark is kept on the population so that the time-to-target
      # hook in evaluatePopulation can read its known optimum
      benchmark = benchmark,

      globalBestCommon = NULL,

      globalBestCommonFitness = NULL,

      globalBestCommonNFE = NA,

      densityMean = NA,

      visionRadius = NA,
      
      mutationRate = MUTATION_MIN,
      
      historyBest = numeric(0),
      
      historyMean = numeric(0),
      
      historyViolation = numeric(0),
      
      historyDiversity = numeric(0),
      
      historyMutationRate = numeric(0),

      # Added for the revision: the two trajectories the review asks for.
      # historyDensity    mean GSO density that drives Equation (9)
      # historyFeasible   fraction of the population satisfying every
      #                   constraint to within CONSTRAINT_TOLERANCE
      historyDensity = numeric(0),

      historyFeasible = numeric(0),

      # running minimum of objective + PENALTY_COMMON * violation, the one
      # quality trace that is comparable across generations and arms
      historyBestCommon = numeric(0)

    )

    return(population)

}
###############################################################################
# Elite selection.
#
# "penalized" reproduces the published behaviour. "feasibility" implements
# the rule the convergence theorem assumes: feasibility first, then
# objective among feasible candidates and violation among infeasible ones.
###############################################################################

selectElite <- function(population){

  mode <- if(exists("ELITISM_MODE")) ELITISM_MODE else "penalized"

  if(mode == "penalized" || length(population$individuals) == 0){
    return(population$best)
  }

  if(mode != "feasibility"){
    stop(sprintf("Unknown ELITISM_MODE: '%s'", mode))
  }

  feasible <- Filter(function(ind) isTRUE(ind$feasible),
                     population$individuals)

  if(length(feasible) > 0){

    objectives <- vapply(feasible, function(ind) ind$objective, numeric(1))

    return(feasible[[which.min(objectives)]])

  }

  violations <- vapply(population$individuals,
                       function(ind) ind$violation, numeric(1))

  population$individuals[[which.min(violations)]]

}
