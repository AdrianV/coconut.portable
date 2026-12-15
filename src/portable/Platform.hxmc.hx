package portable;

import helder.engine.dom.Document;
import helder.engine.dom.Element;
import helder.engine.dom.Node;

/**
 Portable DOM capabilities the kit needs beyond markup: focus, measured
 rectangles, viewport size and focusable-element order.

 On native these read Helder's document host (a Page sets it). Without a host
 (a detached test document) geometry is unavailable: viewport is 0x0 and
 rects are null; focus operations still work on the DOM tree.
**/
class Platform {
	public static function viewport(el:Element):{width:Float, height:Float} {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return {width: 0, height: 0};
		var host = doc.host;
		host.flush();
		var v = host.viewport();
		return {width: v.width, height: v.height};
	}

	public static function rect(el:Element):Null<{x:Float, y:Float, width:Float, height:Float}> {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return null;
		var host = doc.host;
		host.flush();
		var boxes = host.rects(el);
		if (boxes == null || boxes.length == 0) return null;
		var x0 = boxes[0][0], y0 = boxes[0][1], x1 = x0 + boxes[0][2], y1 = y0 + boxes[0][3];
		for (i in 1...boxes.length) {
			var b = boxes[i];
			x0 = Math.min(x0, b[0]);
			y0 = Math.min(y0, b[1]);
			x1 = Math.max(x1, b[0] + b[2]);
			y1 = Math.max(y1, b[1] + b[3]);
		}
		return {x: x0, y: y0, width: x1 - x0, height: y1 - y0};
	}

	public static function activeElement(el:Element):Null<Element> {
		var doc = el.ownerDocument;
		return doc == null ? null : doc.activeElement;
	}

	public static function focus(el:Element):Void
		el.focus();

	public static function blur(el:Element):Void
		el.blur();

	/** Focusable descendants in tab order (the root itself excluded). */
	public static function focusables(root:Element):Array<Element> {
		var out:Array<Element> = [];
		function visit(el:Element) {
			if (el != root && el.focusable() && el.tabIndex >= 0) out.push(el);
			var child = el.firstElementChild;
			while (child != null) {
				visit(child);
				child = child.nextElementSibling;
			}
		}
		visit(root);
		return out;
	}

	public static function scrollIntoView(el:Element, ?center:Bool):Void
		el.scrollIntoView(center == true ? {"block": "center", "inline": "nearest"} : {"block": "nearest", "inline": "nearest"});
}
