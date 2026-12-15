package portable;

import helder.engine.dom.Document;
import helder.engine.dom.DocumentHost;
import helder.engine.dom.Element;
import helder.engine.dom.Event;
import helder.engine.dom.Node;

typedef FileInfo = {
	var name:String;
	var size:Int;
	var mimeType:String;
}

/**
 Portable DOM capabilities the kit needs beyond markup: focus, measured
 rectangles, viewport size and focusable-element order.

 On native these read Helder's document host (a Page sets it). Without a host
 (a detached test document) geometry is unavailable: viewport is 0x0 and
 rects are null; focus operations still work on the DOM tree.
**/
class Platform {
	private static var resizeWatchers:Array<{host:DocumentHost, callback:Void->Void}> = [];
	private static var resizeHooks:Array<{host:DocumentHost, previous:Null<Void->Void>, handler:Void->Void}> = [];
	private static var backHandlers:Array<Void->Bool> = [];
	private static var previousBack:Null<Void->Bool> = null;
	private static var scrollLocks = 0;
	private static var savedBodyStyle:Null<String> = null;
	private static var scrollDocument:Null<Document> = null;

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

	/** Looks up an element by id in the element's document. */
	public static function byId(el:Element, id:String):Null<Element> {
		var doc = el.ownerDocument;
		if (doc == null || id == null) return null;
		return doc.getElementById(id);
	}

	/** Files currently selected in a file input (empty where the host has no picker). */
	public static function inputFiles(el:Element):Array<FileInfo> {
		var out:Array<FileInfo> = [];
		return out;
	}

	public static function scrollIntoView(el:Element, ?center:Bool):Void
		el.scrollIntoView(center == true ? {"block": "center", "inline": "nearest"} : {"block": "nearest", "inline": "nearest"});

	public static function darkScheme(el:Element):Bool {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return false;
		return doc.host.viewport().dark;
	}

	public static function reducedMotion(el:Element):Bool {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return false;
		var prefs = doc.host.viewport().prefs;
		return prefs != null && prefs.reducedMotion;
	}

	public static function clipboardWrite(el:Element, text:String):Void {
		var doc = el.ownerDocument;
		if (doc != null && doc.host != null) doc.host.writeText(text);
	}

	public static function clipboardRead(el:Element, callback:Null<String>->Void):Void {
		var doc = el.ownerDocument;
		if (doc != null && doc.host != null) doc.host.readText(callback) else callback(null);
	}

	/** Subscribes to document layout changes while the host exists. */
	public static function onResize(el:Element, callback:Void->Void):Void->Void {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return () -> {};
		var host = doc.host;
		var existing = null;
		for (hook in resizeHooks) if (hook.host == host) { existing = hook; break; }
		if (existing == null) {
			var previous = host.laidOut;
			var entry:{host:DocumentHost, previous:Null<Void->Void>, handler:Void->Void} = {host: host, previous: previous, handler: null};
			entry.handler = () -> {
				if (previous != null) previous();
				for (watcher in resizeWatchers.copy()) if (watcher.host == host) watcher.callback();
			};
			host.laidOut = entry.handler;
			resizeHooks.push(entry);
		}
		var watcher = {host: host, callback: callback};
		resizeWatchers.push(watcher);
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			resizeWatchers.remove(watcher);
			var still = false;
			for (w in resizeWatchers) if (w.host == host) still = true;
			if (!still) {
				for (i in 0...resizeHooks.length) {
					var hook = resizeHooks[i];
					if (hook.host == host) {
						if (host.laidOut == hook.handler) host.laidOut = hook.previous;
						resizeHooks.splice(i, 1);
						break;
					}
				}
			}
		};
	}

	/** Locks native document scrolling while an overlay is open. */
	public static function lockScroll(el:Element, locked:Bool):Void {
		var doc = el.ownerDocument;
		if (doc == null || doc.body == null) return;
		if (locked) {
			if (scrollLocks == 0) {
				scrollDocument = doc;
				savedBodyStyle = doc.body.getAttribute("style");
				var style = savedBodyStyle == null ? "" : savedBodyStyle;
				if (style.length > 0 && !StringTools.endsWith(style, ";")) style += ";";
				doc.body.setAttribute("style", style + "overflow: hidden");
			}
			scrollLocks++;
		} else if (scrollLocks > 0) {
			scrollLocks--;
			if (scrollLocks == 0 && scrollDocument != null && scrollDocument.body != null) {
				if (savedBodyStyle == null) scrollDocument.body.removeAttribute("style")
				else scrollDocument.body.setAttribute("style", savedBodyStyle);
				savedBodyStyle = null;
				scrollDocument = null;
			}
		}
	}

	/**
	 Registers a LIFO back handler with Helder's App loop (Android back, the
	 browser's history back and Escape). The handler returns true when it
	 consumed the back action.
	**/
	public static function onBack(handler:Void->Bool):Void->Void {
		backHandlers.push(handler);
		if (backHandlers.length == 1) {
			previousBack = helder.app.os.App.onBack;
			helder.app.os.App.onBack = handleBack;
		}
		helder.app.os.App.backDepth = backHandlers.length;
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			backHandlers.remove(handler);
			if (backHandlers.length == 0) {
				helder.app.os.App.onBack = previousBack;
				previousBack = null;
			}
			helder.app.os.App.backDepth = backHandlers.length;
		};
	}

	static function handleBack():Bool {
		var i = backHandlers.length - 1;
		while (i >= 0) {
			var handler = backHandlers[i];
			if (handler()) return true;
			i--;
		}
		return previousBack != null ? previousBack() : false;
	}

	/** Focus enter/leave within a subtree (focusin/focusout). */
	public static function onFocusWithin(el:Element, onEnter:Void->Void, onLeave:Void->Void):Void->Void {
		var onIn:Event->Void = function(_) onEnter();
		var onOut:Event->Void = function(_) onLeave();
		el.addEventListener("focusin", onIn);
		el.addEventListener("focusout", onOut);
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			el.removeEventListener("focusin", onIn);
			el.removeEventListener("focusout", onOut);
		};
	}
}
