# T-test between lrp- and lrp+ E. coli strains (ecoliLeucine), p < 0.05.
# Setup: BiocManager::install(c("genefilter", "ecoliLeucine", "ecolicdf"))
suppressPackageStartupMessages({
  library(ecoliLeucine)
  library(genefilter)
})
data("ecoliLeucine")
eset <- rma(ecoliLeucine)
r <- rowttests(eset, factor(eset$strain))
filtered <- r[which(r$p.value < 0.05), ]
write.csv(filtered, file = "ttest.csv")
cat(nrow(r), "probe sets,", nrow(filtered), "with p < 0.05\n")
print(table(eset$strain))
writeLines(capture.output(sessionInfo()), "sessionInfo.txt")
