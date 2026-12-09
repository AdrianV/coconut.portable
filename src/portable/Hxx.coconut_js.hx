package portable;

class Hxx {
	public static macro function parse(e:haxe.macro.Expr):haxe.macro.Expr
		return coconut.vdom.macros.HXX.parse(e);
}
