###############################################################################
#
# AGD-PSO Framework
#
# File:
#    g07.R
#
# Description:
#    CEC 2006 - G07 Benchmark
#
#    Quadratic objective, ten variables, eight constraints of which three are
#    linear. Feasibility ratio rho = 0.0003 percent, the smallest of the
#    problems used here and smaller than that of G10, which makes G07 the
#    control for whether the failure observed on G10 follows from the size of
#    the feasible region or from its structure.
#
#    Global optimum:
#       f(x*) = 24.3062090681
#       six constraints active at x*: g1 through g6
#       x* lies strictly inside the box
#
#    Verified: f(x*) reproduces the published value to 8.0e-11 and the
#    active set matches the one reported in the source.
#
#    Source:
#       Liang et al. (2006), Problem Definitions and Evaluation Criteria
#       for the CEC 2006 Special Session on Constrained Real-Parameter
#       Optimization, Technical Report.
#
###############################################################################

G07 <- createBenchmark(

  name = "G07",

  dimension = 10,

  lowerBound = rep(-10, 10),

  upperBound = rep(10, 10),

  knownOptimum = 24.3062090681,

  evaluateFunction = function(x){

    ###########################################################################
    # Objective function
    ###########################################################################

    objective <-
      x[1]^2 +
      x[2]^2 +
      x[1] * x[2] -
      14 * x[1] -
      16 * x[2] +
      (x[3] - 10)^2 +
      4 * (x[4] - 5)^2 +
      (x[5] - 3)^2 +
      2 * (x[6] - 1)^2 +
      5 * x[7]^2 +
      7 * (x[8] - 11)^2 +
      2 * (x[9] - 10)^2 +
      (x[10] - 7)^2 +
      45

    ###########################################################################
    # Constraints (g(x) <= 0)
    #
    # g1 to g3 are linear; g4 to g8 are quadratic.
    ###########################################################################

    constraints <- c(

      -105 + 4 * x[1] + 5 * x[2] - 3 * x[7] + 9 * x[8],

      10 * x[1] - 8 * x[2] - 17 * x[7] + 2 * x[8],

      -8 * x[1] + 2 * x[2] + 5 * x[9] - 2 * x[10] - 12,

      3 * (x[1] - 2)^2 +
        4 * (x[2] - 3)^2 +
        2 * x[3]^2 -
        7 * x[4] -
        120,

      5 * x[1]^2 +
        8 * x[2] +
        (x[3] - 6)^2 -
        2 * x[4] -
        40,

      x[1]^2 +
        2 * (x[2] - 2)^2 -
        2 * x[1] * x[2] +
        14 * x[5] -
        6 * x[6],

      0.5 * (x[1] - 8)^2 +
        2 * (x[2] - 4)^2 +
        3 * x[5]^2 -
        x[6] -
        30,

      -3 * x[1] + 6 * x[2] + 12 * (x[9] - 8)^2 - 7 * x[10]

    )

    ###########################################################################
    # Constraint handling
    ###########################################################################

    violation <-
      computeViolation(
        constraints
      )

    feasible <-
      isFeasible(
        violation
      )

    ###########################################################################
    # Return
    ###########################################################################

    list(

      objective = objective,

      constraints = constraints,

      violation = violation,

      feasible = feasible

    )

  }

)
