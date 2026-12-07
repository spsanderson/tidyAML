% Generated manually from roxygen comments in R/select-ranking-coreset.R
\name{select_ranking_coreset}
\alias{select_ranking_coreset}
\title{Select a Ranking-Preserving Regression Coreset}
\description{
Select a compact regression training set that preserves the ranking of anchor model configurations.
}
\usage{
select_ranking_coreset(
  .train_data,
  .rec_obj,
  .parsnip_fns = "all",
  .parsnip_eng = c("lm", "glmnet", "rpart"),
  .split_type = "initial_split",
  .split_args = NULL,
  .coreset_prop = 0.25,
  .n_candidates = 10L,
  .seed = NULL
)
}
\arguments{
\item{.train_data}{A data frame containing the regression outcome and predictors used by \.rec_obj.}
\item{.rec_obj}{A \code{recipes::recipe()} describing the regression problem.}
\item{.parsnip_fns}{Character vector of parsnip model functions passed to \code{fast_regression()}. The default, \code{"all"}, requests all supported regression functions.}
\item{.parsnip_eng}{Character vector of parsnip engines passed to \code{fast_regression()}. The default uses \code{"lm"}, \code{"glmnet"}, and \code{"rpart"}.}
\item{.split_type}{A split function name supported by \pkg{rsample}, passed to \code{fast_regression()}.}
\item{.split_args}{Optional list of arguments passed to the selected \pkg{rsample} split function.}
\item{.coreset_prop}{Proportion of rows to sample for each candidate. Must be greater than zero and no greater than one. Candidate size is at least 30 rows when the training data contain that many rows.}
\item{.n_candidates}{Positive integer number of random candidate subsets to evaluate.}
\item{.seed}{Optional integer seed for fitting and candidate sampling. A supplied seed leaves the caller's R random-number state unchanged.}
}
\details{
The function first fits the requested regression model configurations on the
complete training data. It then samples candidate subsets without replacement
and preserves their original row order, so order-sensitive splits such as
\code{"initial_time_split"} respect the input order. It refits the same
configurations on each subset and scores the Spearman correlation between the
full-data and subset RMSE rankings. Each ranking uses only predictions and
observed outcomes from that fit's testing split. The candidate with the highest
finite correlation is returned. Model configurations and split controls are
passed to \code{fast_regression()}, so callers can choose the parsnip functions,
engines, split type, and split arguments for both anchor and candidate fits.
Supplying \.seed makes the search reproducible without
changing the caller's random-number state. At least two usable model
configurations are required for a ranking, and candidates without a finite
correlation are retained in the diagnostics but cannot be selected.
}
\value{
A named list with class \code{rpc_coreset}, containing \code{data}, the selected candidate data frame; \code{rho}, its Spearman rank correlation; \code{indices}, the selected row positions; \code{full_scores}, the anchor RMSE table; \code{candidate_scores}, diagnostics for every candidate; and the model and split controls used for the search.
}
\examples{
library(recipes)
rec <- recipe(mpg ~ disp + hp + wt, data = mtcars)
coreset <- select_ranking_coreset(
  mtcars, rec,
  .parsnip_fns = c("linear_reg", "decision_tree"),
  .parsnip_eng = c("lm", "rpart"),
  .split_type = "initial_split",
  .split_args = list(prop = 0.75),
  .coreset_prop = 0.5,
  .n_candidates = 3L,
  .seed = 288L
)
coreset$data
coreset$rho
}
\seealso{
\code{\link{fast_regression}}
}
\keyword{models}
\concept{Model_Generator}
