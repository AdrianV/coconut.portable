package coconut.vdom;

@:build(coconut.ui.macros.ViewBuilder.build((_:coconut.vdom.RenderResult)))
@:autoBuild(portable.BrowserViewMacro.autoBuild())
class View extends coconut.diffing.Widget<js.html.Node> {
  macro function hxx(e);
}