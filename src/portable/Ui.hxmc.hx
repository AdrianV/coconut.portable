package portable;

import coconut.diffing.Key;
import coconut.ui.RenderResult;

/** Programmatic VNode construction used while the HXX toolchain probe is isolated. */
class Ui {
	public static inline function text(value:String):RenderResult
		return coconut.helder.ui.Html.text(value);

	public static function element<T>(tag:String, attributes:Dynamic, children:Array<RenderResult>, ?key:Key, ?ref:coconut.ui.Ref<T>):RenderResult
		return coconut.helder.ui.HtmlRuntime.nodeType(tag).vnode(attributes, key, cast ref, children);
}
