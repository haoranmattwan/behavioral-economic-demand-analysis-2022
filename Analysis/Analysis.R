# Preliminaries ---------------------------------------------------------------

library(minpack.lm)

control <- nls.lm.control(maxiter = 1024, maxfev = 5000)
ihs10 <- function(q) asinh(q / 2) / log(10)

# Coefficients and 95% confidence intervals
estimates <- function(fit, terms = names(coef(fit)), ci = TRUE) {
  b <- setNames(coef(fit), terms)
  margin <- if (ci) qt(.975, df.residual(fit)) * sqrt(diag(vcov(fit))) else NA_real_
  lower <- setNames(b - margin, paste0(terms, "_low"))
  upper <- setNames(b + margin, paste0(terms, "_high"))
  as.data.frame(as.list(c(b, lower, upper)))
}

# Data Preparation ------------------------------------------------------------

analysis_dir <- if (dir.exists("Analysis")) "Analysis" else "."
data_file <- Sys.getenv("RATPRICE_DATA", file.path(analysis_dir, "data with bl mean.csv"))

dat <- read.csv(data_file, fileEncoding = "UTF-8-BOM")
required <- c("cond", "subj", "foodfr", "foodr", "socfr", "socr")
stopifnot(all(required %in% names(dat)), nrow(dat) == 91)
stopifnot(
  all(dat$cond %in% 1:4), all(dat$subj %in% 1:4),
  all(dat$subj[dat$cond >= 3] %in% c(2, 3)),
  all(dat$foodfr > 0), all(dat$foodr >= 0),
  all(dat$socfr[dat$cond != 4] > 0), all(dat$socr[dat$cond != 4] >= 0)
)
dat$rat <- c("R2", "R4", "R6", "R8")[dat$subj]

by_rat <- function(phase, reinforcer, price, quantity, model) {
  d <- dat[dat$cond == phase, ]
  rows <- lapply(split(d, d$rat), function(g) {
    g <- g[order(g[[price]]), ]
    stopifnot(!anyDuplicated(g[[price]]))
    fit <- model(g[[price]], g[[quantity]])
    data.frame(Phase = phase, Rat = g$rat[1], Reinforcer = reinforcer, fit)
  })
  do.call(rbind, unname(rows))
}

# Own-Price Demand ------------------------------------------------------------

zben <- function(price, Q0, alpha) {
  ihs10(Q0) * exp(-alpha * Q0 * price / ihs10(Q0))
}

pmax_zben <- function(Q0, alpha) {
  rate <- alpha * Q0 / ihs10(Q0)
  slope <- function(p) 1 - p * log(10) * alpha * Q0 * exp(-rate * p)
  if (slope(1 / rate) > 0) return(NA_real_)
  uniroot(slope, c(0, 1 / rate))$root
}

fit_own <- function(price, quantity) {
  y <- ihs10(quantity)
  fit <- nlsLM(y ~ zben(price, Q0, alpha),
               start = list(Q0 = max(quantity), alpha = 1e-4),
               lower = c(Q0 = 1e-8, alpha = 1e-10), control = control)
  stopifnot(fit$convInfo$isConv)
  b <- estimates(fit)
  b$EV <- 1 / (100 * b$alpha)
  b$Pmax <- pmax_zben(b$Q0, b$alpha)
  b$R2 <- 1 - deviance(fit) / sum(y^2)  # Uncentered R-squared
  b
}

own_price <- rbind(
  by_rat(1, "Food",   "foodfr", "foodr", fit_own),
  by_rat(2, "Social", "socfr",  "socr",  fit_own),
  by_rat(3, "Food",   "foodfr", "foodr", fit_own),
  by_rat(3, "Social", "socfr",  "socr",  fit_own),
  by_rat(4, "Food",   "foodfr", "foodr", fit_own)
)
cat("\nOwn-price demand\n")
print(own_price, digits = 4, row.names = FALSE, width = 160)

# Linear Cross-Price Demand ---------------------------------------------------

fit_linear <- function(price, quantity) {
  y <- ihs10(quantity)
  fit <- lm(y ~ price)
  b <- estimates(fit, c("mu", "kappa"))
  b$R2 <- summary(fit)$r.squared
  b
}

cross_linear <- rbind(
  by_rat(1, "Social", "foodfr", "socr",  fit_linear),
  by_rat(2, "Food",   "socfr",  "foodr", fit_linear)
)
cat("\nLinear cross-price demand\n")
print(cross_linear, digits = 4, row.names = FALSE, width = 160)

# Exponential Cross-Price Demand ----------------------------------------------

fit_exponential <- function(price, quantity) {
  y <- ihs10(quantity)

  # Estimate starting values for both signs of beta.
  rates <- c(-1, 1) / max(price)
  starts <- lapply(rates, function(r) lm(y ~ exp(-r * price)))
  best <- which.min(vapply(starts, deviance, numeric(1)))
  initial <- coef(starts[[best]])

  fit <- nlsLM(y ~ log10(Qalone) + I * exp(-beta * price),
               start = list(Qalone = 10^initial[[1]], I = initial[[2]], beta = rates[best]),
               lower = c(Qalone = 1e-8, I = -Inf, beta = -Inf), control = control)
  stopifnot(fit$convInfo$isConv)

  # Omit confidence intervals for ill-conditioned fits.
  ill_conditioned <- kappa(fit$m$gradient(), exact = TRUE) > 1 / sqrt(.Machine$double.eps)
  b <- estimates(fit, ci = !ill_conditioned)
  b$R2 <- 1 - deviance(fit) / sum((y - mean(y))^2)
  b$IllConditioned <- ill_conditioned
  b
}

cross_exponential <- rbind(
  by_rat(1, "Social", "foodfr", "socr",  fit_exponential),
  by_rat(2, "Food",   "socfr",  "foodr", fit_exponential)
)
cat("\nExponential cross-price demand\n")
print(cross_exponential, digits = 4, row.names = FALSE, width = 160)
