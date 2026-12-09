package portable;

class Hxx {
	public static macro function parse(e:haxe.macro.Expr):haxe.macro.Expr
		return coconut.helder.ui.macros.HXX.parse(e);
}
