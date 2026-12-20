# A Behavioral-Economic Analysis of Demand and Preference for Social and Food Reinforcement in Rats

This study examined how changing the response requirements for food and social interaction affected rats’ demand for each reinforcer and their choices between them.

Kirkman, C., Wan, H., & Hackenberg, T. D. (2022). [A behavioral-economic analysis of demand and preference for social and food reinforcement in rats](https://doi.org/10.1016/j.lmot.2021.101780). *Learning and Motivation, 77*, 101780.

Cyrus Kirkman and Haoran Wan contributed equally as first authors.

[Figures](Figures/) · [Presentations](Presentation/)

## Analysis

The [R script](Analysis/Analysis.R) fits own-price and cross-price demand models. Data are available from the authors on request.

Install `minpack.lm`, save `data with bl mean.csv` in `Analysis/`, and run this command from the project folder.

```sh
Rscript Analysis/Analysis.R
```

The [supplementary Stata scripts](Analysis/Stata/) use `data.dta` and `data_mean.dta` in `Analysis/Stata/`.

[R package versions](renv.lock) · The [MIT license](LICENSE) applies to the code.
