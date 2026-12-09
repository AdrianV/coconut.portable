package portable;

import coconut.ui.View;

class CounterView extends View {
	@:state var count:Int = 0;
	@:state var text:String = "hello";
	@:state var checked:Bool = false;
	@:state var step:Int = 0;

	/** Deliberately non-reactive native-node storage. */
	var input:Dom.InputElement;
	public var lifecycle:Array<String> = [];

	override function viewDidMount()
		lifecycle.push("mount");

	override function viewWillUnmount()
		lifecycle.push("unmount");

	public function focusInput()
		if (input != null) input.focus();

	public function resetText()
		text = "reset";

	function inputChanged(event:Dom.Event) {
		var field:Dom.InputElement = cast event.currentTarget;
		if (field.value == "bad") forceUpdate() else text = field.value;
	}

	/** Drive reconciliation without changing the controlled model value. */
	public function reconcileControls()
		forceUpdate();

	function render() {
		var names = switch step {
			case 0: ["a", "b"];
			case 1: ["b", "a"];
			default: ["b", "a", "c"];
		}
		return Ui.element("div", {
			id: "counter",
			className: "counter",
			style: {color: "red", padding: 8},
			attributes: {"data-test": "portable", "aria-label": "Coconut counter"}
		}, [
			Ui.element("button", {id: "increment", onclick: () -> count++}, [Ui.text("Increment")]),
			Ui.element("span", {id: "value"}, [Ui.text(Std.string(count))]),
			Ui.element("input", {
				id: "editor",
				type: "text",
				value: text,
				oninput: inputChanged
			}, [], null, new coconut.ui.Ref<Dom.InputElement>(v -> input = v)),
			Ui.element("input", {id: "check", type: "checkbox", checked: checked, onclick: () -> checked = !checked}, []),
			Ui.element("button", {id: "reorder", onclick: () -> step++}, [Ui.text("Reorder")]),
			Ui.element("section", {id: "items"}, [for (name in names)
				Ui.element("button", {id: 'item-$name'}, [Ui.text(name)], name)
			]),
			Ui.element("svg:svg", {id: "icon", viewBox: "0 0 10 10"}, [
				Ui.element("svg:rect", {id: "icon-rect", width: 10, height: 10}, []),
			Ui.element("svg:foreignObject", {id: "foreign-object", width: 10, height: 10}, [])
			])
		]);
	}
}
