# F1000Research Figure 4, rebuilt

Updated version of the wiki page
[How to duplicate the process in F1000research article](https://github.com/idekerlab/KEGGscape/wiki/How-to-duplicate-the-process-in-F1000research-article).

![Figure 4](figure4.png)

## Run

Start Cytoscape with KEGGscape installed, then from this folder:

```bash
Rscript -e 'install.packages("BiocManager"); BiocManager::install(c("genefilter", "ecoliLeucine", "ecolicdf", "RCy3", "png", "ragg"))'
```

```bash
Rscript 01_ttest.R
```

```bash
Rscript 02_figure4.R
```

Tested on macOS (arm64) with Cytoscape 3.10.5, KEGGscape 0.9.4, R 4.6.2 and RCy3 2.32.0. Package versions for the t-test step are in `sessionInfo.txt`.

## Changes from the wiki

- `biocLite()` is retired; `BiocManager::install()` replaces it.
- The join picks node-table columns by name. The wiki script uses positions, which no longer match.
- The KGML is downloaded over https and loaded from file. This also works with KEGGscape 0.9.2, whose own KEGG import fails because KEGG now redirects http to https. [KEGGscape 0.9.4](https://github.com/idekerlab/KEGGscape/releases/tag/v0.9.4) fixes that import.
- Merge, style, edge bundling and export are scripted with [RCy3](https://bioconductor.org/packages/RCy3) instead of done in the GUI.
- The export leaves room for labels, which Cytoscape's "fit" ignores.
- KEGGscape makes two views per network, so Cytoscape can style one and export the other. The script replaces them with one.
- The colour key is drawn by the script, not by Cytoscape.
- KEGG's title box is hidden, because its label is cut to "TITLE:Glycine" and the original figure has none.
- Gene borders are `#A9D9A0`, slightly darker than the wiki's `#BFFFBF`, so they show on white.

The pathway is KEGG's current eco00260 map, so its layout and labels differ from the 2014 figure.
