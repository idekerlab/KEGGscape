package org.cytoscape.data.reader.kgml.test;

import static org.junit.Assert.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.net.URL;
import java.util.Collections;

import org.cytoscape.ding.NetworkViewTestSupport;
import org.cytoscape.keggscape.internal.read.kgml.KeggConstants;
import org.cytoscape.keggscape.internal.task.ExpandPathwayContextMenuTaskFactory;
import org.cytoscape.model.CyNetwork;
import org.cytoscape.model.CyNode;
import org.cytoscape.task.read.LoadNetworkURLTaskFactory;
import org.cytoscape.view.model.CyNetworkView;
import org.cytoscape.view.model.View;
import org.cytoscape.view.vizmap.VisualMappingManager;
import org.cytoscape.work.TaskIterator;
import org.cytoscape.work.TaskMonitor;
import org.junit.Test;
import org.mockito.ArgumentCaptor;

/**
 * KEGG redirects http to https, which Java does not follow, so pathways must be
 * requested over https. The URL must also end in a KGML file extension, or
 * Cytoscape opens it with its table importer instead of KEGGscape.
 */
public class ExpandPathwayUrlTest {

	@Test
	public void testExpandUrl() throws Exception {
		final CyNetworkView view = new NetworkViewTestSupport().getNetworkView();
		final CyNetwork network = view.getModel();
		network.getDefaultNodeTable().createListColumn(KeggConstants.KEGG_ID, String.class, false);
		network.getDefaultNodeTable().createColumn(KeggConstants.KEGG_NODE_LABEL_LIST_FIRST, String.class, false);
		final CyNode node = network.addNode();
		network.getRow(node).set(KeggConstants.KEGG_ID, Collections.singletonList("path:eco00260"));
		@SuppressWarnings("unchecked")
		final View<CyNode> nodeView = mock(View.class);
		when(nodeView.getModel()).thenReturn(node);

		final LoadNetworkURLTaskFactory loader = mock(LoadNetworkURLTaskFactory.class);
		when(loader.loadCyNetworks(any(URL.class))).thenReturn(new TaskIterator());
		final TaskIterator tasks = new ExpandPathwayContextMenuTaskFactory(loader, mock(VisualMappingManager.class))
				.createTaskIterator(nodeView, view);
		tasks.next().run(mock(TaskMonitor.class));

		final ArgumentCaptor<URL> url = ArgumentCaptor.forClass(URL.class);
		verify(loader).loadCyNetworks(url.capture());
		assertEquals("https://rest.kegg.jp/get/eco00260/kgml#eco00260.kgml", url.getValue().toString());
	}
}
