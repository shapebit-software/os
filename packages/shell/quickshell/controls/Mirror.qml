// Where an item placed by x stands in a language written right to left,
// such as Arabic, where the windows mirror (packages/language): anchors and
// rows mirror themselves, a position the code works out does not. So such a
// position goes through Mirror.x, as `x: Mirror.x(knob, on ? 15 : 2)`: the
// same from the right edge of its parent, when it mirrors. A position on the
// screen itself, such as a window's in the minimap, does not: the screen is
// the same in every language.
pragma Singleton
import QtQuick

QtObject {
    function x(item: Item, value: real): real {
        return item.LayoutMirroring.enabled && item.parent ? item.parent.width - value - item.width : value;
    }
}
