###############################################################################
#
# AGD-PSO Framework
#
# File:
#    gso.R
#
# Description:
#    GSO-inspired Adaptive Diversity Module.
#
#    This module does NOT implement the complete Glowworm Swarm Optimization
#    algorithm.
#
#    It estimates the population density and adaptively adjusts the mutation
#    rate used by the proposed AGD-PSO algorithm.
#
# Author:
#    Christiano Anderson Neitzke
#
# Version:
#    1.0
#
###############################################################################

###############################################################################
# Euclidean distance.
###############################################################################

computeDistance <- function(x1, x2){
  
  sqrt(sum((x1 - x2)^2))
  
}

###############################################################################
# Computes the number of neighbors of one individual.
###############################################################################

computeNeighbors <- function(index,
                             population,
                             benchmark){
  
  searchRange <-
    benchmark$upperBound -
    benchmark$lowerBound
  
  visionRadius <-
    VISION_RADIUS_FACTOR *
    sqrt(sum(searchRange^2))
  
  xi <- population$individuals[[index]]$x
  
  neighbors <- 0
  
  for(j in seq_along(population$individuals)){
    
    if(j == index){
      
      next
      
    }
    
    xj <- population$individuals[[j]]$x
    
    distance <-
      computeDistance(
        xi,
        xj
      )
    
    if(is.na(distance)){
      
      next
      
    }
    
    if(distance <= visionRadius){
      
      neighbors <- neighbors + 1
      
    }
    
  }
  
  return(neighbors)
  
}

###############################################################################
# Vision radius.
#
# "fixed" reproduces the original rule: a constant fraction of the diagonal
# of the search box, independent of where the population actually is. The
# other two modes follow the population, so the density indicator keeps
# resolving after the swarm has contracted. See config.R.
###############################################################################

computeVisionRadius <- function(population,
                                benchmark,
                                distances = NULL){

  mode <- if(exists("VISION_RADIUS_MODE")) VISION_RADIUS_MODE else "fixed"

  if(mode == "fixed"){

    searchRange <-
      benchmark$upperBound -
      benchmark$lowerBound

    return(VISION_RADIUS_FACTOR * sqrt(sum(searchRange^2)))

  }

  if(mode == "quantile"){

    if(is.null(distances) || length(distances) == 0){
      return(0)
    }

    finite <- distances[is.finite(distances)]

    if(length(finite) == 0){
      return(0)
    }

    radius <- as.numeric(
      stats::quantile(finite, probs = VISION_RADIUS_QUANTILE, names = FALSE)
    )

    # A fully collapsed population gives a zero quantile, which would make
    # every pair a neighbour by the <= test. Fall back to the smallest
    # positive distance so the indicator still separates the individuals
    # that coincide from those that merely sit close.
    if(!is.finite(radius) || radius <= 0){

      positive <- finite[finite > 0]

      radius <- if(length(positive) > 0) min(positive) else EPSILON

    }

    return(radius)

  }

  if(mode == "sd"){

    X <- do.call(rbind, lapply(population$individuals, function(ind) ind$x))

    if(is.null(X) || nrow(X) < 2){
      return(0)
    }

    spread <- mean(apply(X, 2, function(col){
      s <- stats::sd(col)
      if(is.na(s)) 0 else s
    }))

    return(VISION_RADIUS_SD_FACTOR * spread * sqrt(ncol(X)))

  }

  stop(sprintf("Unknown VISION_RADIUS_MODE: '%s'", mode))

}

###############################################################################
# Estimates the population density.
#
# The pairwise distances are computed once per generation, over the
# N(N-1)/2 unordered pairs, and reused both for the vision radius and for
# the neighbour counts. The original implementation walked the N(N-1)
# ordered pairs and evaluated every distance twice; the counts are the same
# and the asymptotic cost is the same, but the constant is halved.
###############################################################################

computePopulationDensity <- function(population,
                                     benchmark){

  n <- length(population$individuals)

  if(n < 2){

    for(i in seq_len(n)){
      population$individuals[[i]]$neighbors <- 0
    }

    population$densityMean  <- 0
    population$visionRadius <- 0

    return(population)

  }

  X <- do.call(rbind, lapply(population$individuals, function(ind) ind$x))

  ###########################################################################
  # Pairwise distances, once
  ###########################################################################

  distanceMatrix <- as.matrix(stats::dist(X, method = "euclidean"))

  if(exists("counterAdd")){
    counterAdd("distanceEvaluations", n * (n - 1) / 2)
  }

  distances <- distanceMatrix[upper.tri(distanceMatrix)]

  ###########################################################################
  # Radius, then counts from the same distances
  ###########################################################################

  visionRadius <-
    computeVisionRadius(
      population = population,
      benchmark  = benchmark,
      distances  = distances
    )

  withinRadius <- distanceMatrix <= visionRadius

  withinRadius[!is.finite(distanceMatrix)] <- FALSE

  diag(withinRadius) <- FALSE

  neighborCounts <- rowSums(withinRadius)

  for(i in seq_len(n)){

    neighbors <- neighborCounts[i]

    if(is.na(neighbors)){
      neighbors <- 0
    }

    population$individuals[[i]]$neighbors <- neighbors

  }

  population$densityMean  <- sum(neighborCounts) / n

  population$visionRadius <- visionRadius

  return(population)

}

###############################################################################
# Adapts the mutation rate according to the population density.
###############################################################################

adaptMutationRate <- function(population){
  
  populationSize <- length(population$individuals)
  
  if(is.na(population$densityMean)){
    
    population$densityMean <- 0
    
  }
  
  density <-
    population$densityMean /
    max(1, populationSize - 1)
  
  density <- max(0, density)
  density <- min(1, density)
  
  population$mutationRate <-
    max(
      MUTATION_MIN,
      min(
        MUTATION_MAX,
        MUTATION_MAX -
          density *
          (MUTATION_MAX - MUTATION_MIN)
      )
    )
  
  return(population)
  
}