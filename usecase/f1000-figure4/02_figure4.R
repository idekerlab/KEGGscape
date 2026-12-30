# Rebuild F1000Research Figure 4 in a running Cytoscape (3.10+, KEGGscape app).
#
# Run 01_ttest.R first, then, from this folder:  Rscript 02_figure4.R
# Setup: BiocManager::install(c("RCy3", "png", "ragg"))
# Adds one new network and the style "KEGG Style p.value"; other networks and
# the stock "KEGG Style" are left alone.
suppressPackageStartupMessages(library(RCy3))

pathway <- "eco00260"
style <- "KEGG Style p.value"
p.max <- 0.05
invisible(cytoscapePing())

# --- 1. Import the pathway ---------------------------------------------------
# KEGGscape 0.9.2's own /keggscape/v1/<id> endpoint requests http://, which KEGG
# now redirects to https://, and Java does not follow that. So download first.
kgml <- file.path(normalizePath(tempdir()), paste0(pathway, ".xml"))
download.file(paste0("https://rest.kegg.jp/get/", pathway, "/kgml"), kgml, quiet = TRUE)
before <- cyrestGET("networks")
invisible(importNetworkFromFile(kgml))
net <- setdiff(cyrestGET("networks"), before)
stopifnot(length(net) == 1)
# KEGGscape makes two views per network, in no fixed order, so Cytoscape can
# style one and export the other. Replace them with a single view. Node positions
# are kept: "KEGG Style" maps them from the node table.
invisible(cyrestDELETE(paste0("networks/", net, "/views")))
invisible(createView(network = net))
stopifnot(length(getNetworkViews(net)) == 1)
nodes <- getTableColumns("node", c("name", "KEGG_ID", "KEGG_NODE_LABEL",
                                   "KEGG_NODE_X", "KEGG_NODE_Y"), network = net)

# --- 2. Join t-test rows to pathway nodes (ttest4pathway.csv) ----------------
# Same join as the wiki: match b-numbers, then key on KEGG_NODE_LABEL.
ttest <- read.csv("ttest.csv", col.names = c("probe", "statistic", "dm", "p.value"))
genes <- regmatches(ttest$probe, regexpr("b[0-9]{4}", ttest$probe))
ttest <- ttest[grepl("b[0-9]{4}", ttest$probe), ]
ids <- lapply(nodes$KEGG_ID, unlist)
merged <- do.call(rbind, lapply(seq_along(genes), function(i) {
  hit <- vapply(ids, function(id) paste0("eco:", genes[i]) %in% id, logical(1))
  labels <- sort(unique(nodes$KEGG_NODE_LABEL[hit]))
  if (length(labels)) data.frame(ttest[i, ], KEGG_NODE_LABEL = labels)
}))
# Fail if nothing matched, or if several probes compete for one node.
stopifnot(!is.null(merged), !anyDuplicated(merged$KEGG_NODE_LABEL))
write.csv(merged, "ttest4pathway.csv", row.names = FALSE, quote = FALSE)

# --- 3. Merge into the node table on KEGG_NODE_LABEL -------------------------
invisible(loadTableData(merged[c("KEGG_NODE_LABEL", "statistic", "dm", "p.value")],
                        data.key.column = "KEGG_NODE_LABEL",
                        table.key.column = "KEGG_NODE_LABEL", network = net))

# --- 4. Style: copy "KEGG Style", then the wiki's Vizmap settings ------------
if (style %in% getVisualStyleNames()) invisible(deleteVisualStyle(style))
invisible(copyVisualStyle("KEGG Style", style))
invisible(setVisualStyle(style, network = net))
# KEGG has changed the map-node colour from #6999AE to #89b9cE since 2014.
fills   <- c("#BFFFBF", "#89b9cE", "#6999AE", "#FFFFFF", "#FEFFFF", "#f5f5f5")
borders <- c("#A9D9A0", "#6999AE", "#6999AE", "#CCCCCC", "#CCCCCC", "#CCCCCC")
invisible({
  setNodeBorderColorMapping("KEGG_NODE_FILL_COLOR", fills, borders, "d",
                            style.name = style, network = net)
  setNodeBorderWidthMapping("KEGG_NODE_FILL_COLOR", fills, c(4, 3, 3, 2, 2, 2), "d",
                            style.name = style, network = net)
  setNodeColorMapping("p.value", c(0, p.max), c("#FF0000", "#FFFFFF"), "c",
                      default.color = "#FFFFFF", style.name = style, network = net)
})

# --- 5. Bundle edges and export with room for labels -------------------------
# KEGG's title box is hidden: the original figure has none, and its label is cut
# at the first comma ("TITLE:Glycine").
invisible(bundleEdges(network = net))
title <- nodes$name[startsWith(nodes$KEGG_NODE_LABEL, "TITLE:")]
if (length(title)) invisible(hideNodes(title, network = net))

# Cytoscape's "fit" measures nodes and ignores label overhang, which is what cut
# off the original. So set the viewport here, leaving 18% spare, and retry until
# the exported drawing clears every edge.
xs <- range(as.numeric(nodes$KEGG_NODE_X))
ys <- range(as.numeric(nodes$KEGG_NODE_Y))
view.height <- getNetworkProperty("NETWORK_HEIGHT", network = net)
view.width <- getNetworkProperty("NETWORK_WIDTH", network = net)
zoom <- 0.82 * min(view.width / diff(xs), view.height / diff(ys))
raw <- file.path(normalizePath(tempdir()), "network.png")
clear <- FALSE
for (attempt in 1:10) {
  setNetworkCenterBypass(mean(xs), mean(ys), network = net)
  setNetworkZoomBypass(zoom, network = net)
  Sys.sleep(1)
  exportImage(raw, "PNG", zoom = 100 * 3600 / view.height, network = net)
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
img <- img[rows[1]:rows[2], cols[1]:cols[2], ]

# --- 6. White margin and colour key ------------------------------------------
pad <- 80; key.w <- 800; key.h <- 90; strip <- key.h + 150
w <- ncol(img) + 2 * pad
h <- nrow(img) + 2 * pad + strip
# ragg writes colours unchanged; macOS's default png() device shifts them.
ragg::agg_png("figure4.png", width = w, height = h, units = "px", res = 300,
              background = "white")
par(mar = rep(0, 4), xaxs = "i", yaxs = "i")
plot.new()
plot.window(c(0, w), c(h, 0)) # one unit per pixel, y downwards
rasterImage(img, pad, h - pad, w - pad, pad + strip, interpolate = FALSE)
x0 <- w - pad - key.w - 40
rasterImage(t(colorRampPalette(c("#FF0000", "#FFFFFF"))(key.w)),
            x0, pad + key.h, x0 + key.w, pad)
rect(x0, pad + key.h, x0 + key.w, pad, border = "#888888", lwd = 0.5)
text(x0 + c(0, key.w / 2, key.w), pad + key.h + 34,
     c("0.00", "p.value", sprintf("%.2f", p.max)), cex = 0.8, col = "#222222")
invisible(dev.off())
cat(sprintf("network %s: %d genes merged; figure4.png %d x %d\n", net, nrow(merged), w, h))
print(merged[c("KEGG_NODE_LABEL", "p.value")], row.names = FALSE)
