# Draw F1000Research Figure 1, KEGG's global map "Metabolic pathways", in a
# running Cytoscape (3.10+, KEGGscape 0.9.5+).
#
# Run from this folder:  Rscript figure1.R [pathway ID, default rn01100]
# Setup: BiocManager::install(c("RCy3", "png"))
# Adds one new network; other networks are left alone.
suppressPackageStartupMessages(library(RCy3))

pathway <- commandArgs(TRUE)[1]
if (is.na(pathway)) pathway <- "rn01100"
stopifnot(grepl("^[a-z]+01100$", pathway))
invisible(cytoscapePing())

# --- 1. Import the pathway ---------------------------------------------------
kgml <- file.path(normalizePath(tempdir()), paste0(pathway, ".xml"))
download.file(paste0("https://rest.kegg.jp/get/", pathway, "/kgml"), kgml, quiet = TRUE)
before <- cyrestGET("networks")
invisible(importNetworkFromFile(kgml))
net <- setdiff(cyrestGET("networks"), before)
stopifnot(length(net) == 1)

nodes <- getTableColumns("node", c("KEGG_NODE_TYPE", "KEGG_NODE_X", "KEGG_NODE_Y"), network = net)
lines <- getTableColumns("edge", "KEGG_EDGE_COLOR", network = net)
if (!"map" %in% nodes$KEGG_NODE_TYPE || anyNA(lines$KEGG_EDGE_COLOR))
  stop("no line colours or pathway names: please update KEGGscape to 0.9.5 or later")

# --- 2. Draw and export ------------------------------------------------------
# KEGGscape makes two views per network and styles only one. Use a single view.
invisible(cyrestDELETE(paste0("networks/", net, "/views")))
invisible(createView(network = net))
stopifnot(length(getNetworkViews(net)) == 1)
invisible(setVisualStyle("KEGG Global Map Style", network = net))

xs <- range(as.numeric(nodes$KEGG_NODE_X)); ys <- range(as.numeric(nodes$KEGG_NODE_Y))
view.height <- getNetworkProperty("NETWORK_HEIGHT", network = net)
view.width <- getNetworkProperty("NETWORK_WIDTH", network = net)
# Leave 10% spare, since Cytoscape's "fit" ignores labels.
zoom <- 0.9 * min(view.width / diff(xs), view.height / diff(ys))
raw <- file.path(normalizePath(tempdir()), "network.png")
clear <- FALSE
for (attempt in 1:10) {
  setNetworkCenterBypass(mean(xs), mean(ys), network = net)
  setNetworkZoomBypass(zoom, network = net)
  Sys.sleep(1)
  exportImage(raw, "PNG", zoom = 100 * 2400 / view.height, network = net)
  img <- png::readPNG(raw)
  if (dim(img)[3] == 4) # flatten transparency onto white
    img <- img[, , 1:3] * c(img[, , 4]) + 1 - c(img[, , 4])
  ink <- img[, , 1] < 1 | img[, , 2] < 1 | img[, , 3] < 1
  rows <- range(which(rowSums(ink) > 0))
  cols <- range(which(colSums(ink) > 0))
  clear <- rows[1] > 1 && cols[1] > 1 && rows[2] < nrow(ink) && cols[2] < ncol(ink)
  if (clear) break
}
if (!clear) stop("drawing still touches the image edge")
pad <- 40
out <- array(1, c(diff(rows) + 1 + 2 * pad, diff(cols) + 1 + 2 * pad, 3))
out[pad + seq_len(diff(rows) + 1), pad + seq_len(diff(cols) + 1), ] <-
  img[rows[1]:rows[2], cols[1]:cols[2], ]
file <- if (pathway == "rn01100") "figure1.png" else paste0(pathway, ".png")
png::writePNG(out, file)
cat(sprintf("network %s: %d compounds, %d lines, %d pathway names; %s %d x %d\n",
            net, sum(nodes$KEGG_NODE_TYPE == "compound"), nrow(lines),
            sum(nodes$KEGG_NODE_TYPE == "map"), file, ncol(out), nrow(out)))
