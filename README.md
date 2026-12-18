
# metabricER

`metabricER` wraps a trained XGBoost classifier that predicts
**oestrogen receptor (ER) status** in breast cancer from bulk
transcriptome and routine clinical variables in the METABRIC cohort. The
package bundles the fitted model with its preprocessing specification
and exposes a single prediction function that accepts a data frame of
features and returns predicted classes.

## Installation

Install the development version from GitHub:

``` r
# install.packages("remotes")
remotes::install_github("skati36/metabricER")
```

## Quick start

The function needs the 66 feature columns listed by `model_info()`: 49
gene expression z-scores, 1 mutation indicator and 16 clinical
variables. Every row must be a complete record. Three cases are reported
separately:

- **Missing columns** raise an error listing the absent column names.
- **Missing values** (`NA` or blank strings) in any required column
  raise an error; the package performs no imputation at prediction time.
- **Unseen category levels** raise an error listing the allowed training
  levels. `"Unknown"` is accepted only for variables where it is a
  training level (see `model_info()$feature_levels`).

This matches the Shiny application, which also requires complete
records.

``` r
library(metabricER)

example_input <- read.csv(system.file("extdata", "example_input.csv",
                                      package = "metabricER"))
head(example_input[, 1:6])
#>      mapt   gata3  bmpr1b   igf1r   bcl2   aph1b
#> 1  1.3602  0.8939  1.2578  1.0683 0.8711  2.0184
#> 2 -0.7768 -1.3566  0.5513 -0.8451 0.6141 -1.2569
#> 3  0.0991 -0.6487  1.2855  0.8838 0.9768  1.2658
#> 4 -1.6186 -1.6454 -0.9422 -0.2340 0.0480 -0.6118
#> 5  0.9183 -0.0362 -0.9191  0.4648 1.0531 -0.2221

predict_er_status(example_input)
#> [1] Positive Positive Positive Positive Positive
#> Levels: Negative Positive
predict_er_status(example_input, type = "prob")
#> [1] 0.9997578 0.8984152 0.9984895 0.6936944 0.9985301
```

The five example patients reproduce the reference outputs shipped in
`inst/extdata/example_output.csv`.

## Model information

``` r
info <- model_info()
info$target
#> [1] "Oestrogen receptor (ER) status"
length(info$features)
#> [1] 66
info$threshold
#> [1] 0.5
info$positive_class
#> [1] "Positive"
```

## Model performance

Measured once on a held-out test set of 381 patients, using a stratified
80/20 split of the 1,904 METABRIC tumours (seed 215).

| Model               | AUROC  | AUPRC  | Accuracy | Precision | Sensitivity | Specificity |
|---------------------|--------|--------|----------|-----------|-------------|-------------|
| Logistic regression | 0.9919 | 0.9977 | 0.9580   | 0.9662    | 0.9795      | 0.8876      |
| Random forest       | 0.9925 | 0.9977 | 0.9528   | 0.9660    | 0.9726      | 0.8876      |
| XGBoost             | 0.9942 | 0.9983 | 0.9580   | 0.9694    | 0.9760      | 0.8989      |

The transcriptome carries almost all of the signal:

| Feature set                          | AUROC  |
|--------------------------------------|--------|
| Clinical variables only              | 0.9001 |
| Transcriptome only (top 50 features) | 0.9928 |
| Clinical + transcriptome             | 0.9942 |

## Interpretation

GATA3 expression dominates the model (58% of total gain). SHAP values
confirm the direction: higher GATA3 pushes the prediction toward
ER-positive, consistent with GATA3 being a master regulator of the
luminal, ER-positive lineage.

<img src="man/figures/roc.png" alt="" width="85%" />

<img src="man/figures/shap.png" alt="" width="85%" />

<img src="man/figures/importance.png" alt="" width="85%" />

## Functions

| Function | Exported | Purpose |
|----|----|----|
| `predict_er_status()` | yes | Predict ER status (or probability) from a feature data frame |
| `model_info()` | yes | Show the target, required features and threshold of the bundled model |

## Data

The model was trained on the METABRIC cohort, distributed through
Kaggle:
<https://www.kaggle.com/datasets/raghadalharbi/breast-cancer-gene-expression-profiles-metabric>

The full dataset is not redistributed with this package. The five
example rows are provided to demonstrate the interface and to check that
predictions match the reference output; they are not an independent test
set.

Pereira, B. et al. (2016). The somatic mutation profiles of 2,433 breast
cancers refine their genomic and transcriptomic landscapes. *Nature
Communications*, 7, 11479.

Curtis, C. et al. (2012). The genomic and transcriptomic architecture of
2,000 breast tumours reveals novel subgroups. *Nature*, 486, 346–352.

## Notes

- The package ships the same fitted XGBoost model as the Shiny
  application, re-packaged as a self-contained 55 KB bundle; the
  original ML export is 64 KB. Neither copy is retrained.
- Inputs must match the training factor levels stored in the bundle;
  missing values and unseen category levels raise an error rather than
  being remapped, matching the Shiny application.
- The model was fitted with R 4.5.0 and xgboost 3.2.1.1.

## License

MIT
