###############################################################################
#
# AGD-PSO Framework
#
# File:
#    test_g02.R
#
# Description:
#    Checks G02 against its published optimum at n = 20, and checks that the
#    scalable form stays well behaved as the dimension grows.
#
###############################################################################

source("../config.R")
source("../core/individual.R")
source("../core/population.R")
source("../benchmark/benchmark_interface.R")
source("../benchmark/benchmark_utils.R")
source("../benchmark/g02.R")

failures <- 0

check <- function(label, condition, detail = ""){
  if(isTRUE(condition)){
    cat(sprintf("  ok    %s\n", label))
  } else {
    cat(sprintf("  FAIL  %s %s\n", label, detail))
    failures <<- failures + 1
  }
}

cat("G02\n")

###############################################################################
# The objective formula, against an independent hand calculation
#
# The CEC 2006 definition is
#
#   f(x) = -| ( sum cos^4(x_i) - 2 prod cos^2(x_i) ) / sqrt( sum i x_i^2 ) |
#
# At x = (1, 1) every term is computable in closed form, so the value below
# is derived from the definition and not from this implementation.
###############################################################################

g02 <- createG02(20)

twoD <- createG02(2)

c1 <- cos(1)

expected <- -abs((2 * c1^4 - 2 * (c1^2)^2) / sqrt(1 * 1 + 2 * 1))

got <- twoD$evaluate(c(1, 1))$objective

check("objective matches the definition at x = (1, 1)",
      abs(got - expected) < 1e-12,
      sprintf("(got %.12e, expected %.12e)", got, expected))

###############################################################################
# The published optimum bounds any feasible point
#
# f* = -0.80361910412559 for n = 20 is the global minimum, so no feasible
# point may score below it. A formula that were mis-scaled would almost
# certainly break this.
###############################################################################

fStar <- -0.80361910412559

set.seed(20060101)

best <- Inf

for(trial in seq_len(4000)){

  x <- runif(20, min = 1e-6, max = 10)

  result <- g02$evaluate(x)

  if(isTRUE(result$feasible) && result$objective < best){
    best <- result$objective
  }

}

check("no sampled feasible point beats the published optimum",
      best >= fStar - 1e-9,
      sprintf("(best sampled %.12f < f* %.12f)", best, fStar))

check("knownOptimum is the published value at n = 20",
      abs(g02$knownOptimum - fStar) < 1e-12)

###############################################################################
# The constraint count does not move with the dimension
###############################################################################

for(d in c(5, 10, 20, 40, 60)){

  bench <- createG02(d)

  probe <- bench$evaluate(rep(3.0, d))

  check(sprintf("D = %2d keeps M = 2", d),
        length(probe$constraints) == 2)

  check(sprintf("D = %2d gives a finite objective", d),
        is.finite(probe$objective),
        sprintf("(got %s)", format(probe$objective)))

  check(sprintf("D = %2d gives a finite violation", d),
        is.finite(probe$violation))

  check(sprintf("D = %2d has knownOptimum NA off n = 20", d),
        if(d == 20) !is.na(bench$knownOptimum) else is.na(bench$knownOptimum))

}

###############################################################################
# Bounds
###############################################################################

bench <- createG02(10)

check("lower bound is positive everywhere", all(bench$lowerBound > 0))

check("upper bound is 10", all(bench$upperBound == 10))

###############################################################################

cat(sprintf("\n%s\n", if(failures == 0) "G02: all checks passed"
                      else sprintf("G02: %d check(s) FAILED", failures)))

if(failures > 0){
  quit(status = 1)
}
