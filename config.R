###############################################################################
# AGD-PSO
# Adaptive Genetic Algorithm with Density Feedback and PSO Refinement
#
# Configuration File
#
# This file centralizes every experimental parameter used by the framework.
# No numeric constants should appear elsewhere in the source code.
#
###############################################################################

###############################################################################
# General Configuration
###############################################################################

# Random seed (NULL = random)
SEED <- NULL

# Number of independent executions
RUNS <- 31

# Maximum Number of Function Evaluations (NFE)
MAX_NFE <- 100000

CONSTRAINT_TOLERANCE <- 1e-6

###############################################################################
# Population
###############################################################################

POP_SIZE <- 100

###############################################################################
# Genetic Algorithm
###############################################################################

# Tournament size
TOURNAMENT_SIZE <- 2

# Crossover
CROSSOVER_RATE <- 0.90

# Mutation (adaptive)
MUTATION_MIN <- 0.005
MUTATION_MAX <- 0.050

###############################################################################
# Particle Swarm Optimization
###############################################################################

# Percentage of elite refined by PSO
ELITE_PERCENTAGE <- 0.10

# Canonical PSO parameters (Clerc & Kennedy)
INERTIA_WEIGHT      <- 0.729
COGNITIVE_FACTOR    <- 1.49445
SOCIAL_FACTOR       <- 1.49445

###############################################################################
# Glowworm Swarm Optimization
###############################################################################

# Neighborhood radius factor
#
# Radius will be computed as:
#
# radius = GSO_RADIUS_FACTOR * sqrt(dimension) * domain_width
#
VISION_RADIUS_FACTOR <- 0.20

GSO_STEP_FACTOR <- 0.02

EPSILON <- 1e-12

# How the vision radius is obtained.
#
#   "fixed"    radius = VISION_RADIUS_FACTOR * ||upperBound - lowerBound||
#              This is the original rule. It does not follow the population,
#              so once the swarm contracts every individual counts every
#              other as a neighbour, the normalised density saturates at 1
#              and the mutation rate stays pinned at MUTATION_RATE_MIN.
#
#   "quantile" radius = the VISION_RADIUS_QUANTILE quantile of the pairwise
#              distances of the current population. This unpins the rate
#              from the floor, but it self-normalises: by construction about
#              VISION_RADIUS_QUANTILE of the pairs fall inside the radius, so
#              the normalised density sits near that level whatever the
#              population is doing. Measured on G06 it swaps a floor for a
#              ceiling (mean rate 0.0453, sd 0.0029 -- the least variable of
#              the three). Kept for comparison, not recommended.
#
#   "sd"       radius = VISION_RADIUS_SD_FACTOR * mean per-coordinate
#              standard deviation * sqrt(dimension). The radius follows the
#              swarm without pinning the indicator to a level: on G06 the
#              rate averages 0.0121 with sd 0.0092, by far the most variable
#              of the three. This is the mode to prefer if the adaptive
#              mechanism is meant to do anything.
#
# Measured by experiments/probe_vision_radius.R; rerun it after changing any
# of these constants.
#
VISION_RADIUS_MODE <- "sd"

VISION_RADIUS_QUANTILE <- 0.10

VISION_RADIUS_SD_FACTOR <- 1.0

###############################################################################
# Constraint Handling
###############################################################################

# Dynamic Linear Penalty
PENALTY_MIN <- 1000
PENALTY_MAX <- 50000

# Penalty coefficient used to rescore solutions on a common scale.
#
# The running best tracked with the evolving lambda(n) is not comparable
# across algorithms: a run whose best penalised value was reached early is
# scored at a small lambda, one whose best came late at a large lambda. Every
# reported penalised figure is therefore recomputed at this single value.
#
PENALTY_COMMON <- PENALTY_MAX

###############################################################################
# Instrumentation
###############################################################################

# Per-stage wall-clock timing. Leave FALSE for runs where only solution
# quality matters: the timers cost a pair of Sys.time() calls per stage
# per generation.
ENABLE_STAGE_TIMING <- FALSE

###############################################################################
# Output
###############################################################################

SAVE_GENERATION_RESULTS <- TRUE

SAVE_EXECUTION_LOG <- TRUE

SAVE_CONVERGENCE <- TRUE

SAVE_DENSITY <- TRUE

###############################################################################
# Graphics
###############################################################################

GENERATE_BOXPLOT <- TRUE

GENERATE_CONVERGENCE_PLOT <- TRUE

GENERATE_DENSITY_PLOT <- TRUE

###############################################################################
# Statistical Analysis
###############################################################################

SIGNIFICANCE_LEVEL <- 0.05
###############################################################################
# Ablation and variant switches
#
# These exist so the 2x2 ablation and the feasibility-preserving variant can
# be run from the same code path as the published algorithm. Leaving them at
# the defaults below reproduces the algorithm as published.
###############################################################################

# FALSE turns off the conditional PSO refinement of elite offspring, leaving
# a GA with the same penalty, elitism and budget.
USE_PSO_REFINEMENT <- TRUE

# FALSE replaces the density-driven mutation rate by MUTATION_FIXED, so the
# O(N^2 D) diversity estimation is skipped entirely.
USE_ADAPTIVE_MUTATION <- TRUE

# The fixed rate used when USE_ADAPTIVE_MUTATION is FALSE. The default is the
# mean adaptive rate observed over the published runs, which equalises the
# expected mutation effort between the two arms of the ablation; comparing
# against any other value would vary two things at once.
MUTATION_FIXED <- 0.0051

# "penalized"   the elite is the individual of lowest penalized fitness.
#               This is what the published runs do, and it does NOT satisfy
#               the feasibility-preserving elitism the convergence theorem
#               assumes: an infeasible candidate displaces a feasible one
#               whenever lambda(n) is small relative to the objective gap.
#
# "feasibility" a feasible individual always outranks an infeasible one;
#               among feasible ones the lowest objective wins, among
#               infeasible ones the lowest violation. This is the rule the
#               theorem assumes.
ELITISM_MODE <- "penalized"

###############################################################################
# Relative gap defining the objective target used for the time-to-target
# analysis: a run reaches the target when it finds a feasible solution whose
# objective is within TARGET_GAP of the known optimum, in relative terms.
###############################################################################

TARGET_GAP <- 0.01
