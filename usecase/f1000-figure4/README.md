# F1000Research Figure 4, rebuilt

Updated version of the wiki page
[How to duplicate the process in F1000research article](https://github.com/idekerlab/KEGGscape/wiki/How-to-duplicate-the-process-in-F1000research-article).

![Figure 4](figure4.png)

## Run

Start Cytoscape with KEGGscape installed, then from this folder:

```bash
Rscript -e 'install.packages("BiocManager"); BiocManager::install(c("genefilter", "ecoliLeucine", "ecolicdf"))'
```

```bash
Rscript 01_ttest.R
```

```bash
uv run 02_figure4.py
```

Tested on macOS (arm64) with Cytoscape 3.10.5, KEGGscape 0.9.2 and R 4.6.2; R package versions are in `sessionInfo.txt`.

## Changes from the wiki

- `biocLite()` is retired; `BiocManager::install()` replaces it.
- The join picks node-table columns by name. The wiki script uses positions, which no longer match.
- The KGML is downloaded over https and loaded from file. KEGGscape 0.9.2's REST import requests `http://rest.kegg.jp`, which now redirects to https, and imports nothing.
- Merge, style, edge bundling and export are scripted instead of done in the GUI.
- The export leaves room for labels, which Cytoscape's "fit" ignores.
- The colour key is drawn by the script, not by Cytoscape.
- KEGG's title box is hidden, because its label is cut to "TITLE:Glycine" and the original figure has none.
- Gene borders are `#A9D9A0`, slightly darker than the wiki's `#BFFFBF`, so they show on white.

The pathway is KEGG's current eco00260 map, so its layout and labels differ from the 2014 figure.
