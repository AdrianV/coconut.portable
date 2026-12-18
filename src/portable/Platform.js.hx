package portable;

import js.Browser;
import js.html.Document;
import js.html.Element;

typedef FileInfo = {
	var name:String;
	var size:Int;
	var mimeType:String;
	var ?path:String;
}

/**
 Portable DOM capabilities the kit needs beyond markup: focus, measured
 rectangles, viewport size and focusable-element order.
**/
class Platform {
	private static var backHandlers:Array<Void->Bool> = [];
	private static var backListening = false;
	private static var backPushed = false;
	private static var backConsumed = false;
	private static var scrollLocks = 0;
	private static var savedOverflow:Null<String> = null;
	private static var scrollDocument:Null<Document> = null;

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

	/** Set a checkbox's indeterminate/mixed visual state. */
	public static function setIndeterminate(el:Element, value:Bool):Void {
		if (el == null) return;
		var input:js.html.InputElement = cast el;
		input.indeterminate = value;
	}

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

	/** Opens the platform file picker for `input` (the browser's own file input dialog). */
	public static function pickFiles(input:Element, title:String, accept:String, multiple:Bool, callback:Array<FileInfo>->Void):Void {
		untyped input.click();
	}

	/** Whether the platform has a system file-dialog capability distinct from the HTML input. */
	public static function hasSystemFileDialog():Bool
		return false;

	/** Looks up an element by id in the element's document. */
	public static function byId(el:Element, id:String):Null<Element> {
		var doc = el.ownerDocument;
		if (doc == null || id == null) return null;
		return doc.getElementById(id);
	}

	/** Files currently selected in a file input (empty where the host has no picker). */
	public static function inputFiles(el:Element):Array<FileInfo> {
		var out:Array<FileInfo> = [];
		var input:Dynamic = el;
		var files:Dynamic = input.files;
		if (files == null) return out;
		for (i in 0...files.length) {
			var file:Dynamic = files[i];
			if (file == null) file = files.item(i);
			if (file == null) continue;
			out.push({name: file.name, size: file.size, mimeType: file.type});
		}
		return out;
	}

	public static function scrollIntoView(el:Element, ?center:Bool):Void
		untyped el.scrollIntoView({"block": center == true ? "center" : "nearest", "inline": "nearest"});

	/** Browsers support `position: sticky` on table header cells. */
	public static function supportsStickyTableHeaders():Bool
		return true;

	public static function darkScheme(el:Element):Bool {
		var win = el.ownerDocument?.defaultView ?? Browser.window;
		return win.matchMedia != null && win.matchMedia("(prefers-color-scheme: dark)").matches;
	}

	public static function reducedMotion(el:Element):Bool {
		var win = el.ownerDocument?.defaultView ?? Browser.window;
		return win.matchMedia != null && win.matchMedia("(prefers-reduced-motion: reduce)").matches;
	}

	public static function clipboardWrite(el:Element, text:String):Void {
		var win = el.ownerDocument?.defaultView ?? Browser.window;
		var nav:Dynamic = win.navigator;
		if (nav != null && nav.clipboard != null && nav.clipboard.writeText != null)
			untyped nav.clipboard.writeText(text);
		else
			writeClipboardFallback(win.document, text);
	}

	public static function clipboardRead(el:Element, callback:Null<String>->Void):Void {
		var win = el.ownerDocument?.defaultView ?? Browser.window;
		var nav:Dynamic = win.navigator;
		if (nav != null && nav.clipboard != null && nav.clipboard.readText != null) {
			untyped nav.clipboard.readText().then(function(text) {
				callback(text == null ? null : Std.string(text));
			}, function(_) {
				callback(null);
			});
		} else callback(null);
	}

	static function writeClipboardFallback(doc:Document, text:String):Void {
		var area:js.html.TextAreaElement = cast doc.createElement("textarea");
		area.value = text;
		area.setAttribute("readonly", "");
		untyped area.style.position = "fixed";
		untyped area.style.opacity = "0";
		doc.body.appendChild(area);
		area.select();
		try untyped doc.execCommand("copy") catch (_:Dynamic) {}
		doc.body.removeChild(area);
	}

	public static function onResize(el:Element, callback:Void->Void):Void->Void {
		var win = el.ownerDocument?.defaultView ?? Browser.window;
		var handler:js.html.Event->Void = function(_) callback();
		win.addEventListener("resize", handler);
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			win.removeEventListener("resize", handler);
		};
	}

	/**
	 Subscribes to size changes of one element (ResizeObserver, plus window
	 resize as a synchronous fallback). The callback fires only when the
	 element's measured width or height actually changed.
	**/
	public static function observeSize(el:Element, callback:Void->Void):Void->Void {
		function sizeNow():{width:Float, height:Float} {
			var r = rect(el);
			return r == null ? {width: 0.0, height: 0.0} : {width: r.width, height: r.height};
		}
		var current = sizeNow();
		function check() {
			var next = sizeNow();
			if (Math.abs(next.width - current.width) > 0.01 || Math.abs(next.height - current.height) > 0.01) {
				current = next;
				callback();
			}
		}
		var win = el.ownerDocument?.defaultView ?? Browser.window;
		var resizeHandler:js.html.Event->Void = function(_) check();
		win.addEventListener("resize", resizeHandler);
		var observer:Dynamic = null;
		var ResizeObserverClass:Dynamic = js.Syntax.code("window.ResizeObserver");
		if (ResizeObserverClass != null) {
			observer = js.Syntax.code("new window.ResizeObserver({0})", function(_) check());
			js.Syntax.code("{0}.observe({1})", observer, el);
		}
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			win.removeEventListener("resize", resizeHandler);
			if (observer != null) js.Syntax.code("{0}.disconnect()", observer);
		};
	}

	public static function lockScroll(el:Element, locked:Bool):Void {
		var doc = el.ownerDocument ?? Browser.document;
		if (doc == null || doc.body == null) return;
		if (locked) {
			if (scrollLocks == 0) {
				scrollDocument = doc;
				savedOverflow = doc.body.style.overflow;
				doc.body.style.overflow = "hidden";
			}
			scrollLocks++;
		} else if (scrollLocks > 0) {
			scrollLocks--;
			if (scrollLocks == 0 && scrollDocument != null && scrollDocument.body != null) {
				scrollDocument.body.style.overflow = savedOverflow == null ? "" : savedOverflow;
				savedOverflow = null;
				scrollDocument = null;
			}
		}
	}

	static function backEvent(_:js.html.Event):Void {
		if (backHandlers.length == 0) return;
		backConsumed = true;
		var handled = false;
		var i = backHandlers.length - 1;
		while (i >= 0) {
			var handler = backHandlers[i];
			if (handler()) {
				handled = true;
				break;
			}
			i--;
		}
		if (handled) {
			if (backHandlers.length > 0) {
				Browser.window.history.pushState({nextuiBack: true}, "");
				backPushed = true;
				backConsumed = false;
			} else {
				backPushed = false;
			}
		} else {
			backPushed = false;
		}
	}

	/**
	 Registers a LIFO back handler backed by browser history/popstate. The
	 handler returns true when it consumed the back action; while at least
	 one handler is registered the page keeps one history entry of its own.
	**/
	public static function onBack(handler:Void->Bool):Void->Void {
		backHandlers.push(handler);
		if (!backListening) {
			backListening = true;
			Browser.window.addEventListener("popstate", backEvent);
			if (!backPushed) {
				Browser.window.history.pushState({nextuiBack: true}, "");
				backPushed = true;
				backConsumed = false;
			}
		}
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			backHandlers.remove(handler);
			if (backHandlers.length == 0) {
				backListening = false;
				Browser.window.removeEventListener("popstate", backEvent);
				if (backPushed && !backConsumed) {
					backPushed = false;
					Browser.window.history.back();
				} else {
					backPushed = false;
				}
				backConsumed = false;
			}
		};
	}

	/** Focus enter/leave within a subtree (focusin/focusout). */
	public static function onFocusWithin(el:Element, onEnter:Void->Void, onLeave:Void->Void):Void->Void {
		var onIn:js.html.Event->Void = function(_) onEnter();
		var onOut:js.html.Event->Void = function(_) onLeave();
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
		var handler:js.html.Event->Void = function(event) {
			var node:js.html.Node = cast event.target;
			for (target in inside) {
				if (target != null && (target == node || target.contains(node))) return;
			}
			callback();
		};
		doc.addEventListener("click", handler, true);
		var removed = false;
		return () -> {
			if (removed) return;
			removed = true;
			doc.removeEventListener("click", handler, true);
		};
	}

	/** Element scroll offset (top and left). */
	public static function scrollTop(el:Element):Float
		return el.scrollTop;

	public static function scrollLeft(el:Element):Float
		return el.scrollLeft;

	public static function setScrollTop(el:Element, top:Float):Void
		el.scrollTop = Std.int(top);

	public static function setScrollLeft(el:Element, left:Float):Void
		el.scrollLeft = Std.int(left);

	/**
	 Nearest ancestor that scrolls vertically (overflow-y auto/scroll/overlay), or
	 null when the page/viewport is the scroll container.
	**/
	public static function scrollParent(el:Element):Null<Element> {
		var doc = el.ownerDocument;
		if (doc == null) return null;
		var node = el.parentElement;
		while (node != null && node != doc.body && node != doc.documentElement) {
			var view = doc.defaultView;
			var style = view == null ? null : view.getComputedStyle(node);
			var oy = style == null ? null : style.overflowY;
			if (oy == "auto" || oy == "scroll" || oy == "overlay") return node;
			node = node.parentElement;
		}
		return null;
	}

	/** Client (padding-box) size of an element, excluding scrollbars and borders. */
	public static function clientWidth(el:Element):Float
		return el.clientWidth;

	public static function clientHeight(el:Element):Float
		return el.clientHeight;

	/** Content height of a scrollable element, including the overflow outside its client box. */
	public static function scrollHeight(el:Element):Float
		return el.scrollHeight;

	/** Turns off native browser scroll anchoring for a virtualized scroller (no-op where unsupported). */
	public static function disableScrollAnchoring(el:Element):Void {
		try untyped el.style.overflowAnchor = "none" catch (_:Dynamic) {}
	}

	/** Subscribes to element scroll events. */
	public static function onScroll(el:Element, callback:Void->Void):Void->Void {
		var handler:js.html.Event->Void = function(_) callback();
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
		var doc = el.ownerDocument ?? Browser.document;
		if (doc == null) return;
		var removed = false;
		var moveHandler:js.html.Event->Void = function(event) {
			var e:js.html.MouseEvent = cast event;
			onMove(e.clientX, e.clientY);
		};
		var upHandler:js.html.Event->Void = null;
		upHandler = function(event) {
			if (removed) return;
			removed = true;
			doc.removeEventListener("mousemove", moveHandler, true);
			doc.removeEventListener("mouseup", upHandler, true);
			var e:js.html.MouseEvent = cast event;
			onEnd(e.clientX, e.clientY);
		};
		doc.addEventListener("mousemove", moveHandler, true);
		doc.addEventListener("mouseup", upHandler, true);
	}
}
