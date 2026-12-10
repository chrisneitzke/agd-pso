# AGD-PSO: stage-wise cost analysis and conditional convergence

Reference implementation and reproduction code for the article

> **AGD–PSO for Constrained Optimization: Stage-Wise Cost Analysis and
> Conditional Convergence.** C. A. Neitzke, O. A. C. Cortes, T. B. Borchartt.

AGD-PSO is a GA/PSO hybrid with a density-driven adaptive mutation rate and a
dynamic penalty for constraints. The article analyses the cost of the
algorithm stage by stage, proves convergence under a feasibility-preserving
elitism rule, and reports what each mechanism contributes.

## What is in the repository

| Path | Contents |
| --- | --- |
| `config.R` | every parameter of the algorithm and of the experiments |
| `algorithms/` | the GA, the PSO step, the GSO-derived density estimation and the hybrid |
| `benchmark/` | the eight benchmark problems and the common interface |
| `core/` | population, individual and counters |
| `experiments/` | the sweeps that produce the data, and the trajectory runner |
| `reproduce/` | **rebuilds the tables and figures of the article from the released data** |
| `data/` | **the released per-run data**, with a README, a checksum for every file and the aggregated summaries behind the tables |
| `colab/` | the notebook that runs the sweeps on Google Colab |
| `REVISION.md` | what changed in the code for the revision, and why |
| `tests/` | unit tests, including known solutions for the benchmarks |
| `analysis/` | plotting and export code of the submitted version, superseded; see below |

## Two different things you may want to do

**Regenerate the tables and figures** of the article from the released per-run
data in `data/`. This is reading and arithmetic: it takes seconds, needs no
optimizer run, and reproduces the published numbers exactly.

```
Rscript reproduce/run_all.R --data data
```

See `reproduce/README.md`. `data/README.md` maps each file to the tables and
figures it backs and gives a checksum for every file.

**Re-run and re-time the optimization**, which produces that data in the first
place. This takes hours and will not reproduce the timing constants on a
different machine, because they are properties of the instance that ran them.

```
Rscript experiments/run_sweep.R E2 --runs 5 --benchmarks G01,G02,G07 --out out/
```

`RODAR_E1.R`, `RODAR_E2.R` and `RODAR_E3.R` are convenience wrappers for the
three timing sweeps.

## The experiments the article reports

Eight problems: every inequality-constrained problem of G01 to G13 except G04,
which is excluded under a stated criterion. Thirty-one independent runs per
cell at a budget of 100,000 evaluations with a population of 100, unless a
sweep varies one of those deliberately.

Every score is compared under one common penalty coefficient. The evolving
coefficient the algorithm uses during a run is not comparable across runs, so
the released data carries both and the comparisons use `FitnessCommon`.

All reported results use the dispersion-based vision radius, Equation (6) of
the article, which is what `VISION_RADIUS_MODE <- "sd"` selects in `config.R`.
The box-based radius of Equation (5) is retained as an ablation arm; under it
the density indicator saturates within about thirty generations, and the
adaptive rate sits at its floor for 96.6% to 99.3% of the run
(`data/trajectories_G02.csv` and `data/trajectories_G07.csv`). To rerun that arm,
set `VISION_RADIUS_MODE <- "fixed"` in `config.R` before running E5;
`data/README.md` gives the command behind every data file.

The results of the revision were executed on Google Colab Pro+ instances
(Intel Xeon at 2.20 GHz, 2 vCPUs, Linux, R 4.6.2).

## Requirements

Base R. No packages beyond those that ship with R are needed, for the
algorithm, the experiments or the reproduction scripts. Developed against
R 4.6.2 and tested against R 4.3.3. With R 4.6.2, rerunning a sweep reproduces
the published per-run rows bit for bit, timings aside; `data/README.md` gives
the command behind every data file and what changes under other versions.

## A note on `analysis/`

The scripts in `analysis/` belong to the submitted version of the article.
They include average diversity and convergence plots that the revision removed
and whose quantity was mis-specified: the recorded series was the penalized
value at the time of evaluation rather than the best value found so far, which
is why those curves rose under minimization. They are kept for provenance and
are not the code behind any figure in the current article. Use `reproduce/`.

## The submitted version

The code, per-run results and figures that accompanied the manuscript as
originally submitted are preserved under the tag
[`v1.0-submitted`](https://github.com/chrisneitzke/agd-pso/tree/v1.0-submitted).

## License

The code is released under the MIT License (`LICENSE`). The data in `data/`
are released under the Creative Commons Attribution 4.0 International License,
CC BY 4.0 (`data/LICENSE`). Both also cover the earlier tagged versions.
