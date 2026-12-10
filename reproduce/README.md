# Regenerating the tables and figures

These scripts rebuild every table and figure of the article that is derived
from data, by reading the released per-run CSV files. They never call the
optimizer.

## Running them

```
Rscript reproduce/run_all.R --data data
```

| Option | Meaning |
| --- | --- |
| `--data` | directory holding the released per-run CSV files, `data` in this repository. Required. |
| `--out` | where to write; default `reproduce/output` |
| `--only` | `tables` or `figures`; default both |

Base R, no packages. A full run takes a few seconds and writes one CSV per
table and one PDF per figure.

## What it checks

Every regenerated value is compared against the number printed in the article.
A line beginning `MISMATCH` means the data and the article disagree and names
both values. **Silence means they agree.** A clean run prints no `MISMATCH`
line at all.

Means and standard deviations are checked at the precision the article prints
them at, so the test is whether the regenerated value would typeset the same
way. P-values are checked on the log scale, because the article prints them to
one or two significant figures.

## What it produces

| Script | Output |
| --- | --- |
| `tables.R` | Tables 3 to 9 of the body and Tables S2 to S5 of the supplementary material |
| `figures.R` | Figures 1a to 1d and 2a, 2b |

A copy of the tables, as these scripts write them with R 4.6.2, is kept in
`data/summaries/`, so a run can be compared with it file by file.

Table 1 (asymptotic complexity) and Table 2 (parameter values) are not derived
from data and are not produced here. Table 10 summarises verdicts that Tables
3 and 4 establish.

## Two things to know before comparing outputs

**The figures are redrawn, not re-rendered.** These scripts plot the same
quantities from the same files as the figures in the article. The published
PDFs came from a separate plotting pass, so line weights, fonts and panel
proportions differ. The curves and the values on the axes do not.

**Table 8 and Table S4 report the same fit on different bases.** Both give the
population size at which the diversity stage overtakes the rest of the
algorithm, and the two tables were computed in different sessions without
being put on a common footing:

- Table 8, on G06, takes the remainder to be wall-clock time minus the
  diversity stage, fitted with an intercept, so it carries the few per cent of
  each run that the three stage timers do not account for. Its R squared comes
  from the five cell means.
- Table S4, on the other seven problems, takes the remainder to be the sum of
  the variation and evaluation stages, fitted through the origin. Its R squared
  comes from the individual runs, so within-cell scatter counts against the fit
  and the values are lower.

`diversityFit()` in `tables.R` implements both and each table is regenerated on
its own basis, which is why both reproduce exactly. On G06 the two conventions
give 3379 and about 3345, a difference of roughly one per cent. Both fall
inside the interval of 3001 to 3581 that the article quotes across the suite,
so nothing in the argument turns on the choice; a reader comparing the two
tables cell by cell should simply know they are not on the same footing.

## The data

The per-run data is in `data/` at the root of the repository, with its own
README mapping each file to the tables and figures it backs, and a checksum
for every file. These scripts expect the file names used there.

Rows whose `Variant` begins with `drift_` are the stability probes: one fixed
configuration re-run at the start, the midpoint and the end of each sweep, so
that machine drift over the sweep can be measured. They are not experimental
results, and `readRuns()` drops them.
