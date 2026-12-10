###############################################################################
#
# AGD-PSO Framework
#
# File:
#    g02.R
#
# Description:
#    G02 from the CEC 2006 constrained benchmark set, in its scalable form.
#
#    G02 is the only problem of the set whose dimension is a parameter while
#    the number of constraints stays at two. That is what makes it the right
#    instrument for a dimension sweep: D varies while M, and the structure of
#    the objective and of the constraints, stay fixed. In G01, G06 and G10 the
#    dimension moves together with the constraint count and with the cost of
#    one evaluation, so a timing difference between them cannot be attributed
#    to D alone.
#
#    Maximise
#
#       | ( sum cos^4(x_i) - 2 prod cos^2(x_i) ) / sqrt( sum i * x_i^2 ) |
#
#    subject to
#
#       g1 = 0.75 - prod x_i        <= 0
#       g2 = sum x_i - 7.5 * n      <= 0
#       0 < x_i <= 10
#
#    The framework minimises, so the objective below is the negated form.
#
#    The published optimum is for n = 20: f* = -0.80361910412559 (as a
#    minimisation). For any other n the optimum is not tabulated, so
#    knownOptimum is NA and the sweep must be read as a cost measurement,
#    not as a solution-quality comparison against a reference.
#
###############################################################################

createG02 <- function(dimension = 20){

  if(dimension < 2){
    stop("G02 needs at least two decision variables")
  }

  knownOptimum <- if(dimension == 20) -0.80361910412559 else NA_real_

  createBenchmark(

    name = sprintf("G02_D%d", dimension),

    dimension = dimension,

    # The formulation has 0 < x_i; a strict zero makes the product
    # constraint degenerate, so the lower bound is held just above it.
    lowerBound = rep(1e-16, dimension),

    upperBound = rep(10, dimension),

    knownOptimum = knownOptimum,

    evaluateFunction = function(x){

      n <- length(x)

      #######################################################################
      # Objective function
      #
      # Computed in logs for the product term: at n = 60 the product of
      # cos^2 underflows in double precision, and the ratio then evaluates
      # to a wrong value rather than to a small one.
      #######################################################################

      sumCos4 <- sum(cos(x)^4)

      cos2 <- cos(x)^2

      prodCos2 <-
        if(any(cos2 == 0)){
          0
        } else {
          exp(sum(log(cos2)))
        }

      denominator <- sqrt(sum(seq_len(n) * x^2))

      objective <-
        if(!is.finite(denominator) || denominator == 0){
          0
        } else {
          -abs((sumCos4 - 2 * prodCos2) / denominator)
        }

      if(!is.finite(objective)){
        objective <- 0
      }

      #######################################################################
      # Constraints (g(x) <= 0)
      #######################################################################

      logProd <-
        if(any(x <= 0)) -Inf else sum(log(x))

      prodX <-
        if(is.finite(logProd)) exp(logProd) else 0

      constraints <- c(

        0.75 - prodX,

        sum(x) - 7.5 * n

      )

      #######################################################################
      # Constraint handling
      #######################################################################

      violation <-
        computeViolation(
          constraints
        )

      feasible <-
        isFeasible(
          violation
        )

      #######################################################################
      # Return
      #######################################################################

      list(

        objective   = objective,

        constraints = constraints,

        violation   = violation,

        feasible    = feasible

      )

    }

  )

}

###############################################################################
# Default instance, so that sourcing this file behaves like the others.
###############################################################################

G02 <- createG02(20)
