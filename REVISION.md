# Revision experiments

What changed in the code for the Evolutionary Intelligence revision, what to
run, and what each sweep answers.

## Run this first

```bash
Rscript experiments/probe_vision_radius.R G06 5 20000
```

Ten minutes. It reports, for each vision-radius mode, how often the adaptive
mutation rate sits at its floor or its ceiling and how much it varies. A mode
pinned at either end carries no information, and the O(N^2 D) cost of
estimating diversity is then paid for nothing. Decide `VISION_RADIUS_MODE`
from its output before starting any sweep.

Measured on G06, 5 runs of 20 000 evaluations:

| Mode | At floor | At ceiling | Mean rate | SD of rate |
|---|---|---|---|---|
| `fixed` | 97.2% | 0.0% | 0.00550 | 0.00374 |
| `quantile` | 0.5% | 0.0% | 0.04526 | 0.00290 |
| `sd` | 0.5% | 0.0% | 0.01208 | 0.00917 |

`fixed` is the published rule and is pinned at the floor. `quantile` is not an
improvement: it self-normalises, so about `VISION_RADIUS_QUANTILE` of the
pairs fall inside the radius by construction and the indicator sits near that
level whatever the population does — it swaps a floor for a ceiling and is the
least variable of the three. `sd` is the only one whose rate actually moves.

## The sweeps

```bash
Rscript experiments/run_sweep.R E1 --out results/sweeps
```

| Sweep | Varies | Fixed | Answers |
|---|---|---|---|
| E1 | N = 25…400 | NFE = 1e5 | does the AGD-PSO / GA ratio grow linearly with N, as Corollary 4.9 predicts |
| E2 | N = 25…400 | G = 999 | does AGD-PSO time grow with N², as Theorem 4.8 predicts |
| E3 | D = 5…60 on G02 | N, NFE | the dependence on dimension, with M and problem structure held |
| E5 | PSO refinement × adaptive mutation | everything else | which mechanism produces the gain |
| E6 | elitism rule | everything else | the variant the convergence theorem assumes, against the published one |
| E7 | G02 | — | an additional inequality-only problem |
| E8 | PSO refinement × adaptive mutation, on G02 at D = 20 | everything else | the E5 ablation on the problem E7 adds |
| E9 | algorithm, ablation arm and elitism rule, on G07 and G08 | N = 100, NFE = 1e5 | the three campaigns on the problems added in revision |
| E10 | the same, on G09 and G12 | N = 100, NFE = 1e5 | the remaining inequality-constrained problems of G01 to G13 |
| E11 | budgets scaled to equal expected time, on all eight problems | AGD-PSO at NFE = 1e5 | quality at equal time, and time to reach the target |

E0 re-runs the comparison of the submitted version (GA, PSO and AGD-PSO on
G01, G06 and G10) with the corrected run-level records.

E1, E2 and E3 measure wall-clock time: run them one at a time with nothing
else on the machine. E5, E6 and E7 do not, and can run in parallel.

Each sweep writes `<sweep>_results.csv` and `<sweep>_environment.csv`,
shuffles the job order with a fixed seed, runs a drift probe at the start,
middle and end, and appends each job as it finishes. Rerunning the same
command resumes: finished jobs are skipped, drift probes are not.

## What changed in the code

**`core/timers.R`** (new) — per-stage wall-clock accumulators and operation
counters, off unless `timerEnable(TRUE)` is called.

**`algorithms/evaluation.R`** — added `updateComparableBests()`, which tracks
two records that do not move with λ(n): the lowest objective among feasible
points, and the lowest `objective + PENALTY_COMMON · violation`.

The column reported until now, `globalBestFitness`, is a running minimum of
the penalised fitness under the *evolving* λ. It is not comparable across
algorithms. On G10 it is scored at λ ≈ 49 951 for GA and AGD-PSO, and at
λ ≈ 1 431 for PSO — that is, PSO's reported result comes from around
generation 9 of 999.

**`algorithms/ga.R` and `algorithms/agdpso.R`** — the rebuilt population now
carries the run-level records forward. It did not before, so `globalBest` was
silently reset every generation for GA and AGD-PSO while PSO, which keeps one
population object for the whole run, never reset it. The same reported column
meant two different things depending on the algorithm.

**`algorithms/gso.R`** — the pairwise distances are computed once per
generation over the N(N−1)/2 unordered pairs and reused for both the radius
and the counts. The previous code walked the N(N−1) ordered pairs and
evaluated every distance twice. Same counts, same asymptotic cost, half the
constant. Added `computeVisionRadius()` with the three modes above.

**`benchmark/g02.R`** (new) — G02 in its scalable form. It is the only problem
of the suite whose dimension is a parameter while M stays at 2, which is what
makes a clean dimension sweep possible. Verified against the CEC 2006
definition and the published optimum by `tests/test_g02.R`.

**`config.R`** — `PENALTY_COMMON`, `VISION_RADIUS_MODE`,
`USE_PSO_REFINEMENT`, `USE_ADAPTIVE_MUTATION`, `MUTATION_FIXED`,
`ELITISM_MODE`, `ENABLE_STAGE_TIMING`. The defaults reproduce the published
algorithm.

**`core/population.R`** — `selectElite()`, so the feasibility-preserving rule
the convergence theorem assumes can be run from the same code path.

## Vectorising the distance computation

Computing the pairwise distances with `stats::dist` instead of an R-level
double loop changed the cost profile substantially:

| | Published | After vectorisation |
|---|---|---|
| Diversity stage, share of runtime | dominant | 5.3% |
| AGD-PSO / GA, G01, N = 100 | ~3× | 1.42× |
| AGD-PSO / PSO, G01, N = 100 | ~5–6× | 3.19× |

The quantity computed is identical and the asymptotic analysis is unaffected:
the O(N² D) term still dominates as N grows, which is what E1 and E2 measure.
What changed is the constant, and with it the claim that diversity estimation
dominates the *measured* per-generation cost at N = 100. That claim was partly
an artefact of interpreter overhead rather than of the complexity.

The revised article reports the vectorised implementation, the one in this
repository. The figures in the table above were measured before the sweeps
were run; the sweep reported in the article gives 1.46 for AGD-PSO / GA on
G01 at N = 100 (Table 7).

## Tests

```bash
cd tests && for f in test_*.R; do Rscript "$f" >/dev/null 2>&1 \
  && echo "ok   $f" || echo "FAIL $f"; done
```

17 tests, all passing: the 16 that were already there plus `test_g02.R`.
