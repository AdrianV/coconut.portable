package portable;

import helder.app.os.App;
import helder.app.os.FileDialog;
import helder.engine.dom.Document;
import helder.engine.dom.DocumentHost;
import helder.engine.dom.Element;
import helder.engine.dom.Event;
import helder.engine.dom.Node;

typedef FileInfo = {
	var name:String;
	var size:Int;
	var mimeType:String;
	var ?path:String;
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
	private static var sizeWatchers:Array<{host:DocumentHost, el:Element, width:Float, height:Float, callback:Void->Void}> = [];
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

	/** Set a checkbox's indeterminate/mixed visual state. */
	public static function setIndeterminate(el:Element, value:Bool):Void {
		if (el == null) return;
		var input:helder.engine.dom.HTMLInputElement = cast el;
		input.indeterminate = value;
	}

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

	/** Test hook for headless runs: replaces the system dialog with a fixed path. */
	@:noCompletion public static var testFilePick:Null<Void->Null<String>> = null;

	static function mimeFor(path:String):String {
		var lower = path.toLowerCase();
		var ext = lower.substring(lower.lastIndexOf(".") + 1);
		return switch ext {
			case "pdf": "application/pdf";
			case "png": "image/png";
			case "jpg" | "jpeg": "image/jpeg";
			case "gif": "image/gif";
			case "webp": "image/webp";
			case "txt": "text/plain";
			case "csv": "text/csv";
			case "json": "application/json";
			case _: "application/octet-stream";
		}
	}

	static function filtersFor(accept:String):Array<{name:String, extensions:Array<String>}> {
		if (accept == null) return [];
		var extensions:Array<String> = [];
		for (raw in accept.split(",")) {
			var part = StringTools.trim(raw);
			if (part.length == 0) continue;
			if (StringTools.startsWith(part, ".")) extensions.push(part.substring(1))
			else if (part == "image/*") extensions = extensions.concat(["png", "jpg", "jpeg", "gif", "webp"])
			else if (part == "text/*") extensions = extensions.concat(["txt", "csv", "json"]);
		}
		return extensions.length == 0 ? [] : [{name: "Supported files", extensions: extensions}];
	}

	/** Opens the native system file dialog (Linux: xdg-desktop-portal; Windows: IFileOpenDialog; macOS: NSOpenPanel). */
	public static function pickFiles(input:Element, title:String, accept:String, multiple:Bool, callback:Array<FileInfo>->Void):Void {
		var path:String = testFilePick != null ? testFilePick() : (App.windows.length == 0 ? null : FileDialog.pick(App.windows[0], title == null || title == "" ? "Choose file" : title, filtersFor(accept)));
		if (path == null) return;
		var name = haxe.io.Path.withoutDirectory(path);
		var size = 0;
		try size = sys.FileSystem.stat(path).size catch (_:Dynamic) {}
		callback([{name: name, size: size, mimeType: mimeFor(path), path: path}]);
	}

	/** Native apps use the system dialog; headless harnesses fall back to the input element. */
	public static function hasSystemFileDialog():Bool
		return App.windows.length > 0;

	/** Files currently selected in a file input (empty where the host has no picker). */
	public static function inputFiles(el:Element):Array<FileInfo> {
		var out:Array<FileInfo> = [];
		return out;
	}

	public static function scrollIntoView(el:Element, ?center:Bool):Void
		el.scrollIntoView(center == true ? {"block": "center", "inline": "nearest"} : {"block": "nearest", "inline": "nearest"});

	/** Native Helder table cells do not stick; virtual grids pin headers with scroll transforms. */
	public static function supportsStickyTableHeaders():Bool
		return false;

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

	static function ensureHostHook(host:DocumentHost):Void {
		for (hook in resizeHooks) if (hook.host == host) return;
		var previous = host.laidOut;
		var entry:{host:DocumentHost, previous:Null<Void->Void>, handler:Void->Void} = {host: host, previous: previous, handler: null};
		entry.handler = () -> {
			if (previous != null) previous();
			for (watcher in resizeWatchers.copy()) if (watcher.host == host) watcher.callback();
			for (watcher in sizeWatchers.copy()) if (watcher.host == host) checkSizeWatcher(watcher);
		};
		host.laidOut = entry.handler;
		resizeHooks.push(entry);
	}

	static function releaseHostHook(host:DocumentHost):Void {
		for (w in resizeWatchers) if (w.host == host) return;
		for (w in sizeWatchers) if (w.host == host) return;
		for (i in 0...resizeHooks.length) {
			var hook = resizeHooks[i];
			if (hook.host == host) {
				if (host.laidOut == hook.handler) host.laidOut = hook.previous;
				resizeHooks.splice(i, 1);
				break;
			}
		}
	}

	static function elementSize(host:DocumentHost, el:Element):{width:Float, height:Float} {
		var boxes = host.rects(el);
		if (boxes == null || boxes.length == 0) return {width: 0.0, height: 0.0};
		var x0 = boxes[0][0], y0 = boxes[0][1], x1 = x0 + boxes[0][2], y1 = y0 + boxes[0][3];
		for (i in 1...boxes.length) {
			var b = boxes[i];
			x0 = Math.min(x0, b[0]);
			y0 = Math.min(y0, b[1]);
			x1 = Math.max(x1, b[0] + b[2]);
			y1 = Math.max(y1, b[1] + b[3]);
		}
		return {width: x1 - x0, height: y1 - y0};
	}

	static function checkSizeWatcher(watcher:{host:DocumentHost, el:Element, width:Float, height:Float, callback:Void->Void}):Void {
		var size = elementSize(watcher.host, watcher.el);
		if (Math.abs(size.width - watcher.width) > 0.01 || Math.abs(size.height - watcher.height) > 0.01) {
			watcher.width = size.width;
			watcher.height = size.height;
			watcher.callback();
		}
	}

	/** Subscribes to document layout changes while the host exists. */
	public static function onResize(el:Element, callback:Void->Void):Void->Void {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return () -> {};
		var host = doc.host;
		ensureHostHook(host);
		var watcher = {host: host, callback: callback};
		resizeWatchers.push(watcher);
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			resizeWatchers.remove(watcher);
			releaseHostHook(host);
		};
	}

	/**
	 Subscribes to size changes of one element. Native has no per-element
	 ResizeObserver: the host's post-layout notification is shared with
	 onResize and each watcher compares the element's measured size, firing
	 only when it actually changed.
	**/
	public static function observeSize(el:Element, callback:Void->Void):Void->Void {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return () -> {};
		var host = doc.host;
		ensureHostHook(host);
		var size = elementSize(host, el);
		var watcher = {host: host, el: el, width: size.width, height: size.height, callback: callback};
		sizeWatchers.push(watcher);
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			sizeWatchers.remove(watcher);
			releaseHostHook(host);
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

	/** Calls back when a click lands outside the given elements (including the elements' subtrees). */
	public static function onOutsideClick(el:Element, inside:Array<Element>, callback:Void->Void):Void->Void {
		var doc = el.ownerDocument;
		if (doc == null) return () -> {};
		var handler:Event->Void = function(event) {
			var node:Node = cast event.target;
			for (target in inside) {
				if (target != null && (target == node || target.contains(node))) return;
			}
			callback();
		};
		doc.addEventListener("click", handler, {capture: true});
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			doc.removeEventListener("click", handler, {capture: true});
		};
	}

	/** Element scroll offset (top and left); 0 when the host has no scroll state for it. */
	public static function scrollTop(el:Element):Float {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return 0;
		var area = doc.host.scrollArea(el);
		return area == null ? 0 : area[5];
	}

	public static function scrollLeft(el:Element):Float {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return 0;
		var area = doc.host.scrollArea(el);
		return area == null ? 0 : area[4];
	}

	public static function setScrollTop(el:Element, top:Float):Void {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return;
		doc.host.scrollTo(el, scrollLeft(el), top, false);
	}

	public static function setScrollLeft(el:Element, left:Float):Void {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return;
		doc.host.scrollTo(el, left, scrollTop(el), false);
	}

	/**
	 Nearest ancestor that scrolls vertically (a scroll container in the host's
	 layout), or null when the document/page is the scroll container.
	**/
	public static function scrollParent(el:Element):Null<Element> {
		var doc = el.ownerDocument;
		if (doc == null || doc.host == null) return null;
		var node = el.parentElement;
		while (node != null) {
			var area = doc.host.scrollArea(node);
			if (area != null && area.length > 6 && area[6] == 1) return node;
			node = node.parentElement;
		}
		return null;
	}

	/** Client (padding-box) size of an element, excluding borders; the host's scroll area when available. */
	public static function clientWidth(el:Element):Float {
		var doc = el.ownerDocument;
		if (doc != null && doc.host != null) {
			var area = doc.host.scrollArea(el);
			if (area != null && area[0] > 0) return area[0];
		}
		var r = rect(el);
		return r == null ? 0 : r.width;
	}

	public static function clientHeight(el:Element):Float {
		var doc = el.ownerDocument;
		if (doc != null && doc.host != null) {
			var area = doc.host.scrollArea(el);
			if (area != null && area[1] > 0) return area[1];
		}
		var r = rect(el);
		return r == null ? 0 : r.height;
	}

	/** Content height of a scrollable element, including the overflow outside its client box. */
	public static function scrollHeight(el:Element):Float {
		var doc = el.ownerDocument;
		if (doc != null && doc.host != null) {
			var area = doc.host.scrollArea(el);
			if (area != null && area.length > 3 && area[3] > 0) return area[3];
		}
		var r = rect(el);
		return r == null ? 0 : r.height;
	}

	/** Native Helder scroll containers do not do browser scroll anchoring; kept for interface parity. */
	public static function disableScrollAnchoring(el:Element):Void {}

	/** Subscribes to element scroll events. */
	public static function onScroll(el:Element, callback:Void->Void):Void->Void {
		var handler:Event->Void = function(_) callback();
		el.addEventListener("scroll", handler);
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			el.removeEventListener("scroll", handler);
		};
	}

	/** Document-level pointer drag started by a mousedown on `el`: move/end callbacks get client coordinates. */
	public static function startPointerDrag(el:Element, onMove:(Float, Float)->Void, onEnd:(Float, Float)->Void):Void {
		var doc = el.ownerDocument;
		if (doc == null) return;
		var removed = false;
		var moveHandler:Event->Void = function(event) {
			var e:helder.engine.dom.MouseEvent = cast event;
			onMove(e.clientX, e.clientY);
		};
		var upHandler:Event->Void = null;
		upHandler = function(event) {
			if (removed) return;
			removed = true;
			doc.removeEventListener("mousemove", moveHandler, {capture: true});
			doc.removeEventListener("mouseup", upHandler, {capture: true});
			var e:helder.engine.dom.MouseEvent = cast event;
			onEnd(e.clientX, e.clientY);
		};
		doc.addEventListener("mousemove", moveHandler, {capture: true});
		doc.addEventListener("mouseup", upHandler, {capture: true});
	}
}
