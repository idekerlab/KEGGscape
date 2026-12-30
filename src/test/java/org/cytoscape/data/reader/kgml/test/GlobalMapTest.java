package org.cytoscape.data.reader.kgml.test;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertTrue;

import java.util.HashSet;
import java.util.Set;

import org.cytoscape.keggscape.internal.read.kgml.KeggConstants;
import org.cytoscape.model.CyEdge;
import org.cytoscape.model.CyNetwork;
import org.cytoscape.model.CyNode;
import org.cytoscape.model.CyRow;
import org.junit.Test;

/**
 * Global maps must keep KEGG's line colors and pathway names.
 */
public class GlobalMapTest extends AbstractKeggReaderTest {

	private static final String KO01100 = "src/test/resources/testData/kgml/metabolic/ko/ko01100.xml";

	@Test
	public void testLineColorsAndPathwayNames() throws Exception {
		final CyNetwork network = loadKGML("Global", KO01100).getModel();

		final Set<String> colors = new HashSet<String>();
		for (final CyEdge edge : network.getEdgeList()) {
			final String color = network.getRow(edge).get(KeggConstants.KEGG_EDGE_COLOR, String.class);
			assertNotNull("Line without a color", color);
			colors.add(color);
		}
		assertEquals(15, colors.size());

		final Set<String> names = new HashSet<String>();
		int maps = 0;
		for (final CyNode node : network.getNodeList()) {
			final CyRow row = network.getRow(node);
			if ("map".equals(row.get(KeggConstants.KEGG_NODE_TYPE, String.class))) {
				maps++;
				names.add(row.get(KeggConstants.KEGG_NODE_LABEL_LIST_FIRST, String.class));
				assertNotNull(row.get(KeggConstants.KEGG_NODE_FILL_COLOR, String.class));
			}
		}
		assertEquals(146, maps);
		assertTrue(names.contains("Glycine, serine and threonine metabolism"));
	}
}
