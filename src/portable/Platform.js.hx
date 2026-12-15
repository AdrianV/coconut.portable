package portable;

import js.Browser;
import js.html.Element;

/**
 Portable DOM capabilities the kit needs beyond markup: focus, measured
 rectangles, viewport size and focusable-element order.
**/
class Platform {
	public static function viewport(el:Element):{width:Float, height:Float} {
		var win = el.ownerDocument?.defaultView ?? Browser.window;
		return {width: win.innerWidth, height: win.innerHeight};
	}

	public static function rect(el:Element):Null<{x:Float, y:Float, width:Float, height:Float}> {
		if (el.getClientRects().length == 0) return null;
		var r = el.getBoundingClientRect();
		return {x: r.left, y: r.top, width: r.width, height: r.height};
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
			if (el != root && canTab(el)) out.push(el);
			var child = el.firstElementChild;
			while (child != null) {
				visit(child);
				child = child.nextElementSibling;
			}
		}
		visit(root);
		return out;
	}

	static function canTab(el:Element):Bool {
		if (el.getAttribute("disabled") != null) return false;
		if (el.getAttribute("hidden") != null) return false;
		var tab = el.getAttribute("tabindex");
		if (tab != null) {
			var value = Std.parseInt(tab);
			if (value != null && value < 0) return false;
		}
		var tag = el.localName;
		var byTag = switch tag {
			case "a" | "area": el.getAttribute("href") != null;
			case "button" | "select" | "textarea": true;
			case "input": (el.getAttribute("type") ?? "text").toLowerCase() != "hidden";
			case "iframe" | "frame" | "object" | "summary": true;
			default: el.getAttribute("contenteditable") != null && el.getAttribute("contenteditable") != "false";
		}
		if (!byTag && tab == null) return false;
		return el.getClientRects().length > 0;
	}

	public static function scrollIntoView(el:Element, ?center:Bool):Void
		untyped el.scrollIntoView({"block": center == true ? "center" : "nearest", "inline": "nearest"});
}
