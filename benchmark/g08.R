###############################################################################
#
# AGD-PSO Framework
#
# File:
#    g08.R
#
# Description:
#    CEC 2006 - G08 Benchmark
#
#    Strongly multimodal objective in two variables with two inequality
#    constraints. Feasibility ratio rho = 0.8560 percent. G08 is the second
#    multimodal problem of the set, at a dimension and a feasible-region size
#    far from those of G02, so the two together separate multimodality from
#    dimension and from the accessibility of the feasible region.
#
#    Global optimum:
#       x*    = (1.22797135260752599, 4.24537336612274885)
#       f(x*) = -0.0958250414180359
#       no constraint is active at x*, which lies strictly inside the box
#
#    Verified: f(x*) reproduces the published value to 4.2e-17 and both
#    constraints are slack at x*, as the source reports.
#
#    The lower bound on x1 is 1e-16 rather than 0: the objective has the form
#    0/0 at x1 = 0, though the limit as x1 -> 0+ is finite because numerator
#    and denominator both vanish as x1^3. The same convention is used for G02,
#    whose product constraint requires strictly positive coordinates. Any
#    point with x1 near zero is infeasible in any case, since g2 then reduces
#    to 1 + (x2 - 4)^2 > 0.
#
#    Source:
#       Liang et al. (2006), Problem Definitions and Evaluation Criteria
#       for the CEC 2006 Special Session on Constrained Real-Parameter
#       Optimization, Technical Report.
#
###############################################################################

G08 <- createBenchmark(

  name = "G08",

  dimension = 2,

  lowerBound = c(1e-16, 0),

  upperBound = c(10, 10),

  knownOptimum = -0.0958250414180359,

  evaluateFunction = function(x){

    ###########################################################################
    # Objective function
    ###########################################################################

    objective <-
      -(sin(2 * pi * x[1])^3 * sin(2 * pi * x[2])) /
      (x[1]^3 * (x[1] + x[2]))

    ###########################################################################
    # Constraints (g(x) <= 0)
    ###########################################################################

    constraints <- c(

      x[1]^2 - x[2] + 1,

      1 - x[1] + (x[2] - 4)^2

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
