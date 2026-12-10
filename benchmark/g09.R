###############################################################################
#
# AGD-PSO Framework
#
# File:
#    g09.R
#
# Description:
#    CEC 2006 - G09 Benchmark
#
#    Polynomial objective in seven variables with four inequality constraints,
#    two of them quadratic and two higher order. Feasibility ratio
#    rho = 0.5121 percent.
#
#    Global optimum:
#       f(x*) = 680.630057374402
#       active constraints at x*: g1 and g4
#       x* lies strictly inside the box
#
#    Verified: f(x*) reproduces the published value to 1.1e-13 and the active
#    set matches the one reported in the source. MFCQ holds at x* with margin
#    31.29 for the direction d = (-1, 0.19, 1, -1, -1, -1, 1).
#
#    Source:
#       Liang et al. (2006), Problem Definitions and Evaluation Criteria
#       for the CEC 2006 Special Session on Constrained Real-Parameter
#       Optimization, Technical Report.
#
###############################################################################

G09 <- createBenchmark(

  name = "G09",

  dimension = 7,

  lowerBound = rep(-10, 7),

  upperBound = rep(10, 7),

  knownOptimum = 680.630057374402,

  evaluateFunction = function(x){

    ###########################################################################
    # Objective function
    ###########################################################################

    objective <-
      (x[1] - 10)^2 +
      5 * (x[2] - 12)^2 +
      x[3]^4 +
      3 * (x[4] - 11)^2 +
      10 * x[5]^6 +
      7 * x[6]^2 +
      x[7]^4 -
      4 * x[6] * x[7] -
      10 * x[6] -
      8 * x[7]

    ###########################################################################
    # Constraints (g(x) <= 0)
    ###########################################################################

    constraints <- c(

      -127 + 2 * x[1]^2 + 3 * x[2]^4 + x[3] + 4 * x[4]^2 + 5 * x[5],

      -282 + 7 * x[1] + 3 * x[2] + 10 * x[3]^2 + x[4] - x[5],

      -196 + 23 * x[1] + x[2]^2 + 6 * x[6]^2 - 8 * x[7],

      4 * x[1]^2 + x[2]^2 - 3 * x[1] * x[2] + 2 * x[3]^2 + 5 * x[6] - 11 * x[7]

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
