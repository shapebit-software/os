// A page of Settings for the keyboard layouts to switch between with
// Super+Space: the chosen ones, each with a button to remove it, and a search
// to add others.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services
import qs.language

Column {
    id: page

    // The chosen layouts: the setting, or the compositor's until it is set.
    readonly property list<string> chosen: Keyboard.chosen
    readonly property string query: search.text.trim().toLowerCase()
    readonly property var found: query ? Object.keys(Keyboard.names)
        .filter(code => !chosen.includes(code)
            && (code + " " + Keyboard.names[code]).toLowerCase().includes(query))
        .slice(0, 30) : []

    function set(codes: list<string>) {
        LanguageSettings.keyboards = codes;
    }

    spacing: 22

    component Entry: Item {
        id: entry

        required property string modelData
        required property int index
        property string action
        // Whether it removes, which shows in the danger color.
        property bool removes
        signal acted

        width: parent?.width ?? 0
        height: 48

        Rectangle {
            visible: entry.index > 0
            width: parent.width
            height: 1
            color: Theme.lineSoft
        }
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 16
            width: 28
            anchors.verticalCenter: parent.verticalCenter
            text: Keyboard.languageOf(entry.modelData)
            color: Theme.textStrong
            font { family: Theme.font; pixelSize: Theme.fontSize(11); weight: Font.Bold }
        }
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 52
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 52 - actionText.width - 32
            elide: Text.ElideRight
            text: Keyboard.nameOf(entry.modelData)
            color: Theme.textStrong
            font { family: Theme.font; pixelSize: Theme.fontSize(13) }
        }
        SettingsLink {
            id: actionText
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            text: entry.action
            name: `${entry.action} ${Keyboard.nameOf(entry.modelData)}`
            color: entry.removes ? Theme.dangerInk : Theme.accentText
            onTapped: entry.acted()
        }
    }

    SettingsList {
        visible: page.chosen.length > 0

        Repeater {
            model: page.chosen

            Entry {
                // The last layout stays.
                action: page.chosen.length > 1 ? qsTr("Remove") : ""
                removes: true
                onActed: page.set(page.chosen.filter(c => c !== modelData))
            }
        }
    }

    SettingsField {
        id: search
        hint: qsTr("Add a keyboard")
    }

    SettingsList {
        visible: page.found.length > 0

        Repeater {
            model: page.found

            Entry {
                action: qsTr("Add")
                onActed: {
                    page.set([...page.chosen, modelData]);
                    search.text = "";
                }
            }
        }
    }
}
