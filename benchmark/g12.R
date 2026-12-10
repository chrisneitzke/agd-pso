###############################################################################
#
# AGD-PSO Framework
#
# File:
#    g12.R
#
# Description:
#    CEC 2006 - G12 Benchmark
#
#    Quadratic objective in three variables with a single disjunctive
#    constraint: the feasible region is the union of 729 balls of radius 0.25
#    centred on the integer grid {1,...,9}^3, so a point is feasible when it
#    lies inside at least one of them. Feasibility ratio rho = 4.7797 percent.
#
#    Global optimum:
#       x*    = (5, 5, 5)
#       f(x*) = -1
#       no constraint is active at x*, which is the centre of one ball and
#       lies strictly inside the box
#
#    Verified: f(x*) reproduces the published value exactly, the constraint is
#    slack by 0.0625 there, and a Monte Carlo estimate of the feasible
#    fraction gives 4.788 percent against the published 4.7797 percent.
#
#    The minimum over the 729 centres is computed in closed form rather than
#    by enumeration: the squared distance separates across coordinates, so the
#    nearest centre is obtained by rounding each coordinate into {1,...,9}.
#    This is exact and removes a factor of 729 from every evaluation.
#
#    Source:
#       Liang et al. (2006), Problem Definitions and Evaluation Criteria
#       for the CEC 2006 Special Session on Constrained Real-Parameter
#       Optimization, Technical Report.
#
###############################################################################

G12 <- createBenchmark(

  name = "G12",

  dimension = 3,

  lowerBound = rep(0, 3),

  upperBound = rep(10, 3),

  knownOptimum = -1,

  evaluateFunction = function(x){

    ###########################################################################
    # Objective function
    ###########################################################################

    objective <-
      -(100 - (x[1] - 5)^2 - (x[2] - 5)^2 - (x[3] - 5)^2) / 100

    ###########################################################################
    # Constraint (g(x) <= 0)
    #
    # Nearest grid centre, coordinate by coordinate.
    ###########################################################################

    nearest <- pmin(pmax(round(x), 1), 9)

    constraints <- c(

      sum((x - nearest)^2) - 0.0625

    )

    ###########################################################################
    # Constraint handling
    ###########################################################################

    violation <- computeViolation(constraints)

    feasible <- isFeasible(violation)

    list(

      objective = objective,

      constraints = constraints,

      violation = violation,

      feasible = feasible

    )

  }

)
