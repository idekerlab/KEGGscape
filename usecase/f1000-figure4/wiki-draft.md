# Outlines
1. Importing KEGG pathway and Exporting KEGG node table
2. Preprocessing the microarray data in ecoliLeucine package
3. How to integrate Pathway and T-test result in Cytoscape

Updated in December 2026. The code was tested with Cytoscape 3.10.5, KEGGscape 0.9.4 and R 4.6.2. To run everything from scripts instead of the GUI, see [usecase/f1000-figure4](https://github.com/idekerlab/KEGGscape/tree/master/usecase/f1000-figure4).

# Importing KEGG pathway and Exporting KEGG node table
- Import a pathway(eco00260), please refer https://github.com/idekerlab/KEGGscape/wiki/How-to-import-KGML-with-KEGGscape
  * We recommend you use KEGG API to download kgml quickly. Please use **https**.
```
curl -o eco00260.xml https://rest.kegg.jp/get/eco00260/kgml
```
  * With [KEGGscape 0.9.4](https://github.com/idekerlab/KEGGscape/releases/tag/v0.9.4) or later, you can also import the pathway directly while Cytoscape is running. This does not work in 0.9.2, because KEGG now redirects http to https.
```
curl http://localhost:1234/keggscape/v1/eco00260
```
- Select the node table and export it (**File --> Export --> Table to File...**) as **keggnode.csv**.

# Preprocessing the microarray data in ecoliLeucine package

## Preprocessing with R(bioconductor)
Following R commands generates t-test results between two groups, mutants and controls, in a global expression profile. Here we filtered the T-test results (with threshold p.value < 0.05).

```R
if (!requireNamespace("BiocManager", quietly = TRUE)) install.packages("BiocManager")
BiocManager::install(c("genefilter", "ecoliLeucine", "ecolicdf"))
library("ecoliLeucine")
library("genefilter")
data("ecoliLeucine")
eset = rma(ecoliLeucine)
r = rowttests(eset, factor(eset$strain))
filtered = r[r$p.value < 0.05,]
write.csv(filtered, file="ttest.csv")
```

## Preprocessing T-test matrix with R
Here we append a column for merging KEGG pathway and T-test matrix.
To append a column please run following R commands in the folder that has **ttest.csv** and **keggnode.csv**.
These commands generate a table named **ttest4pathway.csv**.

```R
ttest = read.csv("ttest.csv")
names(ttest)[1] = "probe"
kegg = read.csv("keggnode.csv")

# Keep the probes that have a b-number, such as b2913 in serA_b2913_st
ttest = ttest[grepl("b[0-9]{4}", ttest$probe),]
bnumber = regmatches(ttest$probe, regexpr("b[0-9]{4}", ttest$probe))

# For each probe, find the labels of the pathway nodes that contain the gene
rows = lapply(seq_along(bnumber), function(i) {
  label = sort(unique(kegg$KEGG_NODE_LABEL[grepl(bnumber[i], kegg$KEGG_ID)]))
  if (length(label) > 0) data.frame(ttest[i,], KEGG_NODE_LABEL = label)
})
write.csv(do.call(rbind, rows), file="ttest4pathway.csv", row.names=FALSE)
```

The table should have seven rows: asd, gcvP, kbl, serA, serC, tdh and tdcB...

# How to integrate Pathway and T-test result in Cytoscape
The screenshots below are from an older Cytoscape, so the dialogs look a little different now.

## Importing T-test result for KEGG pathway
* Click **Import Table From File** toolbar icon and open ttest4pathway.csv
* Import **To an unassigned table** like this ![](https://raw.githubusercontent.com/idekerlab/KEGGscape/master/wiki/images/import-ttest.png)

## Merging tables for microarray data and KEGG pathway
* Click menubar(**Tools --> Merge --> Tables...**), and set like following image.
![](https://raw.githubusercontent.com/idekerlab/KEGGscape/master/wiki/images/merge-setting.png)

## Vizmapping T-test P-values to the KEGG Pathway
Click **Style** from **Control Panel**, and set Vizmap like this. Pathway map nodes are now `#89b9cE` in **KEGG_NODE_FILL_COLOR**, not `#6999AE` as in the image.
![](https://raw.githubusercontent.com/idekerlab/KEGGscape/master/wiki/images/vizmap-setting.png)

Finally bundle edges from menubar(**Layout --> Bundle Edges --> All Nodes and Edges**).

Before you export the image, zoom out a little after **Fit Content**. It does not leave room for node labels, so labels at the edge can be cut off.

And you will get

![Glycine, serine and threonine metabolism in E. coli, with enzymes colored by t-test p-value](https://raw.githubusercontent.com/idekerlab/KEGGscape/master/usecase/f1000-figure4/figure4.png)

This is F1000Research Figure 4 redrawn on KEGG's current eco00260 map, so the layout and some names differ from [the published figure](https://f1000researchdata.s3.amazonaws.com/manuscripts/4838/3151f06f-ccf4-46bd-baf4-f58bd5f3353d_figure4.gif). The color key was added by the script.
