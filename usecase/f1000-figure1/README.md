# F1000Research Figure 1: import a KEGG global map

How to draw a figure like Figure 1 of the
[KEGGscape paper](http://f1000research.com/articles/3-145/v1): KEGG's global map
"Metabolic pathways", pathway ID `rn01100`.

![Metabolic pathways, rn01100](figure1.png)

You need Cytoscape 3.10 or later and [KEGGscape 0.9.5](https://github.com/idekerlab/KEGGscape/releases/tag/v0.9.5) or later. Version 0.9.4 also imports the map, but draws every line in dark grey and leaves out the pathway names.

## Import the map

Use any one of these.

**From a file.** Download the KGML, then open it with **File → Import → Network from File...**

```bash
curl -o rn01100.xml https://rest.kegg.jp/get/rn01100/kgml
```

**From a URL.** Import this address as a network from URL. Keep `#rn01100.kgml` at the end; without it, Cytoscape opens the file as a table.

```
https://rest.kegg.jp/get/rn01100/kgml#rn01100.kgml
```

**From the command line,** while Cytoscape is running:

```bash
curl http://localhost:1234/keggscape/v1/rn01100
```

You get a network called "Metabolic pathways [rn01100]". Dots are compounds, lines are reactions and light blue boxes are pathway names, placed and coloured as on the KEGG map. If it looks unstyled, choose **KEGG Global Map Style** in the **Style** panel.

## Export the figure

You can export the network from Cytoscape with **File → Export → Network to Image...**

`figure1.R` does the import and the export in one go, and leaves room for labels at the edge. With Cytoscape running, from this folder:

```bash
Rscript -e 'install.packages("BiocManager"); BiocManager::install(c("RCy3", "png"))'
```

```bash
Rscript figure1.R
```

This adds one network to your session and writes `figure1.png`.

## Highlight one organism

`rn01100` is the reference map, so nearly all of it is coloured. In an organism's own map, KEGG greys out the parts that the organism lacks, as in much of the published figure. Import that map instead, for example `eco01100` for *E. coli*, or give its ID to the script to write `eco01100.png`:

```bash
Rscript figure1.R eco01100
```

## Differences from the published figure

KEGG has extended the map since 2014, so it has more reactions and pathways, and some colours and positions have changed. The published figure is [here](https://f1000researchdata.s3.amazonaws.com/manuscripts/4838/3151f06f-ccf4-46bd-baf4-f58bd5f3353d_figure1.gif).

Tested on macOS (arm64) with Cytoscape 3.10.5, KEGGscape 0.9.5, R 4.6.2 and RCy3 2.32.0.
