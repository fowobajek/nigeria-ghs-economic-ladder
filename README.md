# F42 · Current placement on a social ladder

Nigeria General Household Survey–Panel, Wave 5 (2023–24), public-use release v03.

**Use [Figure_1.py](Figure_1.py) for the revised manuscript.** The figure displays the unweighted distribution of current self-placement among direct respondents. Bar heights are percentages and labels are counts. The five-year item and age-restricted sensitivity estimates are excluded. This display does not establish a population distribution or individual movement between steps.

## Draw Figure 1 from completed results

The Python script reads an existing local summary. It never calls R or reads survey microdata. Run the following in a Python environment from this repository. Replace both example paths with private locations outside the checkout. The output directory must be new.

```sh
python3 -m pip install reportlab pypdfium2 Pillow
python3 Figure_1.py /private/path/results/ladder_marginals.csv /private/path/new-figure
```

The first argument can also be the results directory containing `ladder_marginals.csv`. The command writes a vector `Figure_1.pdf` and a 1200 dpi `Figure_1.png`. Check the files with the manuscript before use. The drawing limits follow the manuscript axes. Out-of-range inputs are rejected to prevent clipping.

The PDF and PNG were checked using Python 3.12, ReportLab 4.4.10, pypdfium2 5.13.0 and Pillow 13.0.0. The drawing uses the Vera fonts supplied with ReportLab.

### Inputs and interpretation

The script selects `item == s3aqm4a` and `domain == all` from the saved marginals. It checks the ordered steps, the common denominator and agreement between counts and unrounded percentages. The denominator comes from the private input.

An alternative input is the reviewed `F42_Aggregate.csv` or the private, current-item-only `Figure_1.csv` with columns `step,numerator,denominator,percent`. Retain the full precision of the percentages.

### Optional EPS artwork

[Export_EPS.py](Export_EPS.py) converts the one-page PDF into an EPS with text outlined. It requires PyMuPDF and the native Cairo, librsvg and GLib GObject libraries. On macOS with Homebrew, the library packages are `cairo`, `librsvg` and `glib`. Use the same new output directory created above.

```sh
python3 -m pip install PyMuPDF
python3 Export_EPS.py /private/path/new-figure/Figure_1.pdf
```

This step writes `Figure_1.eps` beside the PDF and refuses to replace an existing EPS. The EPS creation timestamp depends on the export time.

## Original analysis and earlier figure

[F42.R](F42.R) is the unchanged standalone R analysis. It requires `haven`. The public version omits private denominator targets. Its audit file retains observed counts. Anyone reproducing the underlying analysis must obtain the authorised SPSS release separately from the [World Bank Microdata Library](https://microdata.worldbank.org/catalog/6410).

To start from an authorised release, the original commands below run the synthetic check and then the analysis. **Skip both commands when working from saved summaries.** Use a new private results directory.

```sh
Rscript --vanilla F42.R --self-test
Rscript --vanilla F42.R --run /private/path/spss /private/path/results
```

[F42_Figure_1.R](F42_Figure_1.R) is retained for earlier editions. It plots counts as bar heights. The Python script above produces the current artwork directly.

## File integrity and privacy

Run `shasum -a 256 -c SHA256SUMS` in the repository to check the tracked source files and README against the [checksum list](SHA256SUMS). The ignore rules allow only the named code and documentation files. Keep private inputs, results, figures, logs, linkage keys and manuscripts outside this repository. No data or estimates are distributed here.
