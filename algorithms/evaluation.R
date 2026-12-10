###############################################################################
#
# AGD-PSO Framework
#
# File:
#    evaluation.R
#
# Description:
#    Evaluation routines for individuals and populations.
#
# Author:
#    Christiano Anderson Neitzke
#
# Version:
#    1.0
#
###############################################################################

###############################################################################
# Evaluates one individual.
###############################################################################

evaluateIndividual <- function(individual,
                               benchmark,
                               currentNFE,
                               maxNFE){
  
  ###########################################################################
  # Benchmark evaluation
  ###########################################################################
  
  result <- benchmark$evaluate(individual$x)
  
  individual$objective   <- result$objective
  individual$constraints <- result$constraints
  individual$violation   <- result$violation
  individual$feasible <- result$feasible
  
  ###########################################################################
  # Penalized fitness
  ###########################################################################
  
  individual$fitness <- computeFitness(
    
    objective  = individual$objective,
    
    violation  = individual$violation,
    
    currentNFE = currentNFE,
    
    maxNFE     = maxNFE,
    
    penaltyMin = PENALTY_MIN,
    
    penaltyMax = PENALTY_MAX
    
  )
  
  ###########################################################################
  # Update Personal Best (PSO)
  ###########################################################################
  
  if(individual$fitness < individual$pbestFitness){
    
    individual$pbest <- individual$x
    
    individual$pbestFitness <- individual$fitness
    
  }
  
  return(individual)
  
}

###############################################################################
# Evaluates the entire population.
###############################################################################

evaluatePopulation <- function(population,
                               benchmark,
                               maxNFE = MAX_NFE){
  
  bestFitness <- Inf
  bestIndex   <- 1
  
  totalFitness <- 0
  totalViolation <- 0
  
  ###########################################################################
  # Evaluate every individual
  ###########################################################################
  
  evaluated <- 0
  
  for(i in seq_along(population$individuals)){
    
    if(population$nfe >= maxNFE){
      break
    }
    
    evaluated <- evaluated + 1
    
    population$individuals[[i]] <-
      
      evaluateIndividual(
        
        individual = population$individuals[[i]],
        
        benchmark = benchmark,
        
        currentNFE = population$nfe,
        
        maxNFE = maxNFE
        
      )
    
    #######################################################################
    # Number of Function Evaluations
    #######################################################################
    
    population$nfe <- population$nfe + 1
    
    #######################################################################
    # Running statistics
    #######################################################################
    
    totalFitness <-
      totalFitness +
      population$individuals[[i]]$fitness
    
    totalViolation <-
      totalViolation +
      population$individuals[[i]]$violation
    
    #######################################################################
    # Global best
    #######################################################################
    
    if(population$individuals[[i]]$fitness < bestFitness){
      
      bestFitness <- population$individuals[[i]]$fitness
      
      bestIndex <- i
      
    }
    
  }
  
  ###########################################################################
  # Store best solution
  ###########################################################################
  
  population$best <-
    cloneIndividual(
      population$individuals[[bestIndex]]
    )
  
  population$bestFitness <-
    population$best$fitness
  
  ###########################################################################
  # Update Global Best
  ###########################################################################

  population <- updateGlobalBest(population)

  ###########################################################################
  # Comparable records
  #
  # population$globalBestFitness is a running minimum of the penalised
  # fitness taken under the evolving lambda(n). It is not comparable across
  # runs or algorithms: a run whose best penalised value was reached early is
  # scored at a small lambda, one whose best came late at a large lambda.
  #
  # The two records below are running minima of quantities that do not move
  # with lambda, so they are comparable:
  #
  #   globalBestFeasible  lowest OBJECTIVE among points satisfying the
  #                       constraints to within the feasibility tolerance
  #
  #   globalBestCommon    lowest objective + PENALTY_COMMON * violation,
  #                       that is, every point scored at one fixed lambda
  ###########################################################################

  population <- updateComparableBests(population)
  
  ###########################################################################
  # Population statistics
  ###########################################################################
  
  population$historyBest <-
    c(population$historyBest,
      population$bestFitness)
  
  population$historyMean <-
    c(
      population$historyMean,
      totalFitness / evaluated
    )
  
  population$historyViolation <-
    c(
      population$historyViolation,
      totalViolation / evaluated
    )
  
  ###########################################################################
  # Diversity
  ###########################################################################
  
  X <- do.call(
    
    rbind,
    
    lapply(
      
      population$individuals,
      
      function(ind) ind$x
      
    )
    
  )
  
  diversity <- mean(
    
    apply(
      X,
      2,
      function(col){
        
        s <- sd(col)
        
        if(is.na(s)) 0 else s
        
      }
      
    )
    
  )
  
  population$historyDiversity <- c(population$historyDiversity, diversity)
  
  population$historyMutationRate <- c(population$historyMutationRate, population$mutationRate)

  ###########################################################################
  # Density and feasibility trajectories
  #
  # densityMean is the quantity Equation (9) reads; it is NA in the arms of
  # the ablation that never estimate density. The feasible fraction counts
  # individuals of the CURRENT population satisfying every constraint to
  # within CONSTRAINT_TOLERANCE, which is a population statistic and not the
  # running best.
  ###########################################################################

  population$historyDensity <-
    c(population$historyDensity,
      if(is.null(population$densityMean)) NA_real_
      else as.numeric(population$densityMean))

  violations <-
    vapply(population$individuals,
           function(ind) if(is.null(ind$violation)) NA_real_ else ind$violation,
           numeric(1))

  population$historyFeasible <-
    c(population$historyFeasible,
      mean(violations <= CONSTRAINT_TOLERANCE, na.rm = TRUE))

  population$historyBestCommon <-
    c(population$historyBestCommon,
      if(is.null(population$globalBestCommonFitness)) NA_real_
      else population$globalBestCommonFitness)

  return(population)
  
}

###############################################################################
# Updates the global best solution.
###############################################################################

updateGlobalBest <- function(population){
  
  if(population$bestFitness < population$globalBestFitness){
    
    population$globalBest <-
      cloneIndividual(population$best)
    
    population$globalBestFitness <-
      population$bestFitness
    
  }
  
  return(population)
  
}
###############################################################################
# Comparable running bests.
#
# Both records below are minima of quantities that do not change as lambda(n)
# grows, so unlike globalBestFitness they can be compared across algorithms
# and across runs.
###############################################################################

updateComparableBests <- function(population){

  lambdaCommon <-
    if(exists("PENALTY_COMMON")) PENALTY_COMMON else PENALTY_MAX

  for(individual in population$individuals){

    if(is.null(individual$objective) || is.na(individual$objective)){
      next
    }

    #########################################################################
    # Best feasible, by objective
    #########################################################################

    if(isTRUE(individual$feasible)){

      if(is.null(population$globalBestFeasibleObjective) ||
         individual$objective < population$globalBestFeasibleObjective){

        population$globalBestFeasible <- cloneIndividual(individual)

        population$globalBestFeasibleObjective <- individual$objective

        population$globalBestFeasibleNFE <- population$nfe

      }

      #######################################################################
      # First attainment of the objective target
      #######################################################################

      if(is.na(population$targetNFE) &&
         !is.null(population$benchmark) &&
         !is.null(population$benchmark$knownOptimum) &&
         !is.na(population$benchmark$knownOptimum)){

        target <-
          population$benchmark$knownOptimum +
          TARGET_GAP * abs(population$benchmark$knownOptimum)

        if(individual$objective <= target){

          population$targetNFE <- population$nfe

          population$targetTime <-
            if(is.null(population$runStartTime)) NA_real_
            else as.numeric(difftime(Sys.time(),
                                     population$runStartTime, units = "secs"))

        }

      }

    }

    #########################################################################
    # Best penalised at the common lambda
    #########################################################################

    commonFitness <-
      individual$objective + lambdaCommon * individual$violation

    if(is.na(commonFitness)){
      next
    }

    if(is.null(population$globalBestCommonFitness) ||
       commonFitness < population$globalBestCommonFitness){

      population$globalBestCommon <- cloneIndividual(individual)

      population$globalBestCommonFitness <- commonFitness

      population$globalBestCommonNFE <- population$nfe

    }

  }

  return(population)

}
