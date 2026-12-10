# Per-run data for the AGD-PSO revision

Every row is one independent run. Runs are seeded with the integer of the run
index, so each is reproducible. All files were produced on Google Colab Pro+
instances (Intel Xeon @ 2.20 GHz, 2 vCPUs, Linux, R 4.6.2); `E3_environment.csv`
is the machine capture taken during one of the sweeps.

Rows whose `Variant` begins with `drift_` are not experimental results. They are
one fixed reference configuration re-run at the start, the midpoint and the end of
each sweep, so that machine drift over the sweep can be measured. Exclude them
before any analysis.

## Files

| File | Contents | Backs |
| --- | --- | --- |
| `E0_baseline_G01_G06_G10.csv` | AGD-PSO, GA and PSO at 100,000 evaluations, N=100, 31 runs | Table 3 (G01, G06, G10), Table 4 |
| `E7_baseline_G02.csv` | AGD-PSO, GA and PSO at 100,000 evaluations on G02 (D=20) | Table 3 (G02), Table 4 |
| `E9_G07_G08.csv` | Baseline, 2x2 ablation and elitism rules on G07 and G08 | Table 3 (G07, G08), Table 5, Table 6, Table S3 |
| `E10_G09_G12.csv` | Baseline, 2x2 ablation and elitism rules on G09 and G12 | Table 3 (G09, G12), Table 5, Table 6, Table S3 |
| `E5_ablation_dispersion_radius_G01_G06_G10.csv` | 2x2 ablation under the dispersion-based vision radius | Table 5 (G01, G06, G10), Table S3 |
| `E5_ablation_fixed_radius_G01_G06_G10.csv` | 2x2 ablation under the fixed vision radius | Table S3 |
| `E8_ablation_G02.csv` | 2x2 ablation on G02 | Table 5 (G02), Table S3 |
| `E6_elitism_G01_G06_G10.csv` | Penalized-fitness against feasibility-preserving elitism | Table 6 |
| `E1_population_sweep_fixed_budget.csv` | N in {25,50,100,200,400} at a fixed budget of 100,000 evaluations, G01, G06 and G10 | Table 7, Figure 2a |
| `E2_population_sweep_fixed_generations.csv` | N in {25,50,100,200,400} at a fixed count of 999 generations, G06 only | Table 8, Figure 2a |
| `E2_population_sweep_fixed_generations_suite.csv` | the same sweep on the seven other inequality-constrained problems | Table S4, Table S5 |
| `E3_dimension_sweep_run1.csv` | D in {5,10,20,40,60} on G02; stability probes drifted +17.6% | Section 5.7, Figure 2b |
| `E3_dimension_sweep_run2.csv` | Independent repetition of the dimension sweep; drift +9.1% | Section 5.7 (agreement check) |
| `E3_environment.csv` | CPU model, core count, R version and platform of the execution instance | Section 5.1 |
| `E11_approximately_equal_time.csv` | Time-calibrated budgets, 8 problems x 3 algorithms x 31 runs | Table 9, Table S2 |
| `trajectories_G02.csv` | Per-generation density, mutation rate, diversity and feasible fraction on G02 | Figure 1a, 1b, 1c |
| `trajectories_G07.csv` | Per-generation trajectories on G07 | Figure 1d |

`summaries/` holds the aggregated summaries behind the tables: one CSV per
table of the article that is derived from data (Tables 3 to 9 and S2 to S5), as
`Rscript reproduce/run_all.R --data data --only tables` writes them with R 4.6.2.
Other versions of R can differ in the last digits of the smallest p-values.

## Key columns

| Column | Meaning |
| --- | --- |
| `Benchmark`, `Dimension`, `N`, `MaxNFE` | problem, dimension, population size, evaluation budget |
| `Algorithm` | `AGDPSO`, `GA` or `PSO` |
| `Variant` | experimental arm; `published` is the baseline configuration |
| `VisionMode` | vision-radius rule: `fixed` or `sd` (dispersion-based) |
| `Run`, `Seed` | run index and the seed used, which are equal |
| `FitnessCommon` | final score under the common penalty coefficient, lambda = 49951. **Use this for every comparison across algorithms or runs.** |
| `FitnessEvolving` | final score under the evolving coefficient lambda(n). Not comparable across runs. |
| `FeasibleObjective` | objective value of the best feasible solution found, empty when none was found |
| `FeasibleFound` | TRUE if a feasible point was visited at any time during the run |
| `FinalViolation` | aggregated constraint violation of the returned solution; 0 means the returned solution is feasible |
| `FeasibleNFE` | evaluation count at which the best feasible solution was found |
| `TargetNFE`, `TargetTime` | first evaluation, and elapsed seconds, at which a **feasible** individual reached f(x*) + 0.01*abs(f(x*)); empty when never reached |
| `TimeSeconds` | wall-clock seconds for the run |
| `TimeDiversity`, `TimeVariation`, `TimeEvaluation` | per-stage seconds; recorded for AGD-PSO only |
| `DistanceEvals` | pairwise distance evaluations performed; recorded for AGD-PSO only |
| `Generations`, `NFE` | generations completed and evaluations performed |

The two feasibility proportions reported in the article are derived as follows:
the *found* proportion counts rows with `FeasibleFound == TRUE`, and the
*returned* proportion counts rows with `FinalViolation <= 1e-6`.

## Trajectory files

`trajectories_G02.csv` and `trajectories_G07.csv` hold one row per generation per
run rather than one row per run, with columns `Generation`, `Density`,
`MutationRate`, `Diversity`, `FeasibleFraction`, `MeanViolation` and `BestCommon`.
`trajectories_G02.csv` carries no `Benchmark` column; it is G02, which is
identifiable from the data, since its feasible fraction is 1.000 at generation 0.

## How each file was produced

Every command runs from the root of the repository. A sweep writes
`<sweep>_results.csv` to the directory given with `--out`; the files here are
those outputs, renamed.

| File | Command |
| --- | --- |
| `E0_baseline_G01_G06_G10.csv` | `Rscript experiments/run_sweep.R E0` |
| `E1_population_sweep_fixed_budget.csv` | `Rscript experiments/run_sweep.R E1 --runs 5` |
| `E2_population_sweep_fixed_generations.csv` | `Rscript experiments/run_sweep.R E2 --runs 5` |
| `E2_population_sweep_fixed_generations_suite.csv` | `Rscript experiments/run_sweep.R E2 --runs 5 --benchmarks G01,G02,G07,G08,G09,G10,G12` |
| `E3_dimension_sweep_run1.csv`, `E3_dimension_sweep_run2.csv` | `Rscript experiments/run_sweep.R E3 --runs 5`, in two separate sessions |
| `E5_ablation_dispersion_radius_G01_G06_G10.csv` | `Rscript experiments/run_sweep.R E5` |
| `E5_ablation_fixed_radius_G01_G06_G10.csv` | `Rscript experiments/run_sweep.R E5`, with `VISION_RADIUS_MODE <- "fixed"` in `config.R` |
| `E6_elitism_G01_G06_G10.csv` | `Rscript experiments/run_sweep.R E6` |
| `E7_baseline_G02.csv` | `Rscript experiments/run_sweep.R E7` |
| `E8_ablation_G02.csv` | `Rscript experiments/run_sweep.R E8` |
| `E9_G07_G08.csv` | `Rscript experiments/run_sweep.R E9` |
| `E10_G09_G12.csv` | `Rscript experiments/run_sweep.R E10` |
| `E11_approximately_equal_time.csv` | `Rscript experiments/run_sweep.R E11` |
| `trajectories_G02.csv`, `trajectories_G07.csv` | `Rscript experiments/run_trajectories.R --benchmark G02`, and the same with `G07` |

Each run is seeded with its run index, so a sweep rerun with the same options
reproduces the published rows. With R 4.6.2, the version that produced the
data, one repeat of every sweep in the table except E11 (for the seven-problem
E2 file, on G08), and of both trajectory runs, was rerun from a clean clone of
the repository and matched the published rows bit for bit in every column
except the timings (`TimeSeconds`, the three stage timers and `TargetTime`).

Other versions of R can round the last bit of some operations differently, and
over a long run that is enough for a trajectory to drift. Under R 4.3.3 the
final results (`FitnessCommon`, `FeasibleObjective`, `FinalViolation` and the
counts) still matched to at least 14 significant digits, but in some runs on
G02, G06, G08 and G09 the diagnostic columns `MeanMutationRate`,
`FinalDiversity` and `FeasibleNFE` differed. None of the tables or figures that
`reproduce/` regenerates reads those three columns.

E11 is the exception by design: before running, it calibrates the GA and PSO
budgets against the cost per evaluation measured on the machine that runs it,
so its budgets, and with them its results, depend on that machine.

## Checksums

| File | MD5 | Rows |
| --- | --- | --- |
| `E0_baseline_G01_G06_G10.csv` | `b8f7ece1b906e4db01d78a6859d2b74c` | 282 |
| `E7_baseline_G02.csv` | `db4622b2e4253b8e50ba33383900a68a` | 96 |
| `E9_G07_G08.csv` | `2e6e493c2db78b7c4e9d2dca232f49ae` | 561 |
| `E10_G09_G12.csv` | `2ddeb45608aef3f9f88d47921f65a0b5` | 561 |
| `E5_ablation_dispersion_radius_G01_G06_G10.csv` | `8a9b148b59872464e23d7d1020e637e4` | 376 |
| `E5_ablation_fixed_radius_G01_G06_G10.csv` | `3cc00bf1afef9945275ce426f3fd1aee` | 375 |
| `E8_ablation_G02.csv` | `1893a6c8e2ad9305dabf6f93a62f61fd` | 127 |
| `E6_elitism_G01_G06_G10.csv` | `ebdf50993cf8bf5d85f96d63d5f25130` | 189 |
| `E1_population_sweep_fixed_budget.csv` | `a1b0429e62e20a8c551c19f2bfef714e` | 228 |
| `E2_population_sweep_fixed_generations.csv` | `21414d042eebcc7dda2ded6d28bf4906` | 78 |
| `E2_population_sweep_fixed_generations_suite.csv` | `7dd7f651f5300353f7f97f9e159c2eeb` | 528 |
| `E3_dimension_sweep_run1.csv` | `6bb91225a0b405e3466ddfe1bbbaedca` | 78 |
| `E3_dimension_sweep_run2.csv` | `adfb7cba41e896212380f9b624963da6` | 78 |
| `E3_environment.csv` | `24c9a7d4f8fe5e5658e398841034ab25` | 2 |
| `E11_approximately_equal_time.csv` | `a026c9abe2042c117ad6b80d53c755d4` | 747 |
| `trajectories_G02.csv` | `87e99310cadd96e172050a16fb5be824` | 30000 |
| `trajectories_G07.csv` | `c0835afff1d4d8a0befc4bc644c070ed` | 30000 |

## License

These files are released under the Creative Commons Attribution 4.0
International License (CC BY 4.0); see `LICENSE` in this directory. Please cite
the article when you use them.
