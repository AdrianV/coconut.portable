package portable;

class BrowserViewMacro {
	public static function autoBuild():Array<haxe.macro.Expr.Field>
		return coconut.diffing.macros.ViewBuilder.autoBuild(macro : coconut.vdom.RenderResult);
}
