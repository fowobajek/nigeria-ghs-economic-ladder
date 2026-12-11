# Current economic ladder placement

Standalone replication code for F42, Nigeria General Household Survey Panel Wave 5 (2023–24), public use release v03. Obtain the SPSS files separately under the [World Bank Microdata Library terms](https://microdata.worldbank.org/catalog/6410). No survey data or study estimates are distributed here.

## Reproduction

The analysis uses R with haven and survey. The figure uses base R. Test the analysis on fictional records before using the authorised release. Run from this directory, replacing the example paths with local paths. Both output folders must be new and outside the repository.

```sh
shasum -a 256 -c SHA256SUMS
Rscript F42.R --self-test
Rscript F42.R --run /path/to/spss /private/path/results
Rscript F42_Figure_1.R /private/path/results /private/path/display
```

The last command constructs a display CSV and a vector PDF from completed outputs. A reviewed F42_Aggregate.csv can replace the input directory for figure reproduction. Treat all outputs as private. Review small cells and overlapping margins before sharing any tables. Never commit data, logs, participant keys, estimates, figures or manuscripts.

## Interpretation

These are unweighted distributions among direct respondents. The future item has an uncertain referent. Do not infer individual transitions or population probabilities.

## Audit checks

The public analysis script omits the fixed numeric targets used for private denominator checks. It computes the observed counts and retains the original derivations and estimation code. The audited column is therefore empty. Confirm the release and inspect the observed counts locally.
