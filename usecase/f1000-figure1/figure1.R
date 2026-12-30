# Draw F1000Research Figure 1, KEGG's global map "Metabolic pathways", in a
# running Cytoscape (3.10+, KEGGscape app).
#
# Run from this folder:  Rscript figure1.R [pathway ID, default rn01100]
# Setup: BiocManager::install(c("RCy3", "xml2", "png"))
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

# --- 2. Read what KEGGscape 0.9.4 leaves out: line colours, pathway names ----
doc <- xml2::read_xml(kgml)
entries <- xml2::xml_find_all(doc, "entry")
graphics <- xml2::xml_find_first(entries, "graphics")
entry <- data.frame(id = xml2::xml_attr(entries, "id"), type = xml2::xml_attr(entries, "type"),
                    color = xml2::xml_attr(graphics, "fgcolor"))
line.color <- setNames(entry$color, entry$id)

# A line's colour is on the entry that has the reaction's ID.
reactions <- xml2::xml_find_all(doc, "reaction")
ends <- function(tag) lapply(reactions, function(r)
  xml2::xml_attr(xml2::xml_find_all(r, tag), "id"))
colors <- do.call(rbind, Map(function(id, name, s, p)
  data.frame(expand.grid(s = s, p = p, stringsAsFactors = FALSE), name = name,
             color = line.color[[id]]),
  xml2::xml_attr(reactions, "id"), xml2::xml_attr(reactions, "name"),
  ends("substrate"), ends("product")))
colors$key <- paste(colors$name, colors$s, colors$p)

# --- 3. Colour the lines -----------------------------------------------------
nodes <- getTableColumns("node", c("SUID", "name"), network = net)
entry.id <- setNames(sub(".*:", "", nodes$name), nodes$SUID)
edges <- do.call(rbind, lapply(cyrestGET(paste0("networks/", net))$elements$edges, function(e)
  data.frame(SUID = as.integer(e$data$SUID), name = e$data$name,
             s = entry.id[[as.character(e$data$source)]],
             p = entry.id[[as.character(e$data$target)]])))
edges$KEGG_EDGE_COLOR <- colors$color[match(paste(edges$name, edges$s, edges$p), colors$key)]
stopifnot(!anyNA(edges$KEGG_EDGE_COLOR))
invisible(loadTableData(edges[c("SUID", "KEGG_EDGE_COLOR")], data.key.column = "SUID",
                        table = "edge", table.key.column = "SUID", network = net))

# --- 4. Add the pathway names as nodes ---------------------------------------
g <- graphics[entry$type == "map"]
maps <- data.frame(name = paste0("path:", pathway, ":", entry$id[entry$type == "map"]),
                   KEGG_NODE_TYPE = "map",
                   KEGG_NODE_LABEL = xml2::xml_attr(g, "name"),
                   KEGG_NODE_LABEL_LIST_FIRST = xml2::xml_attr(g, "name"),
                   KEGG_NODE_X = xml2::xml_attr(g, "x"), KEGG_NODE_Y = xml2::xml_attr(g, "y"),
                   KEGG_NODE_WIDTH = xml2::xml_attr(g, "width"),
                   KEGG_NODE_HEIGHT = xml2::xml_attr(g, "height"),
                   KEGG_NODE_LABEL_COLOR = "#333333", KEGG_NODE_FILL_COLOR = "#8FD1E0")
invisible(addCyNodes(maps$name, network = net))
invisible(loadTableData(maps, data.key.column = "name", table.key.column = "name", network = net))

# --- 5. Draw and export ------------------------------------------------------
# KEGGscape makes two views per network and styles only one. Use a single view.
invisible(cyrestDELETE(paste0("networks/", net, "/views")))
invisible(createView(network = net))
stopifnot(length(getNetworkViews(net)) == 1)
invisible(setVisualStyle("KEGG Global Map Style", network = net))

x <- as.numeric(xml2::xml_attr(graphics, "x")); y <- as.numeric(xml2::xml_attr(graphics, "y"))
xs <- range(x, na.rm = TRUE); ys <- range(y, na.rm = TRUE)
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
            net, nrow(nodes), nrow(edges), nrow(maps), file, ncol(out), nrow(out)))
