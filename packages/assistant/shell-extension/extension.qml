// What the assistant adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/assistant.qml, with its
// QML as the module qs.assistant beside it: Settings > Assistant and its pages,
// its panel and the edge that opens it, its voice mode's pill, its button on
// the bars and in the hot corner, Super, and the tidying up of dictated text.
pragma Translator: "assistant"
import QtQuick
import qs.assistant
import qs.dictation
import qs.extras
import qs.services

Extension {
    id: extension

    // The assistant answers the actions it asks of the shell from the start.
    readonly property bool connected: Assistant.connected
    // The extras of Settings > Assistant: the model's first, then its vision
    // projector, then the rest, such as dictation's, which voice needs.
    readonly property var assistantExtras: {
        const model = Assistant.model?.extra ?? "";
        const rank = e => e.id === model ? 0 : e.id === `${model}-vision` ? 1 : 2;
        return Extras.list.slice().sort((a, b) => rank(a) - rank(b));
    }
    // The memory a local model holds while loaded: its files, read into
    // memory, and room for the conversation.
    readonly property string modelMemory: {
        const extra = Extras.list.find(e => e.id === Assistant.model?.extra);
        const vision = Extras.list.find(e => e.id === `${Assistant.model?.extra}-vision` && e.installed);
        return `${(((extra?.bytes ?? 0) + (vision?.bytes ?? 0) + 1300000000) / 1e9).toFixed(1)} GB`;
    }

    name: "assistant"
    api: 2
    sections: [
        // The models and the downloads of the one on this computer, and how
        // it loads; then pages: its voice, what it can do, what it may do
        // unasked, and where it shows.
        { id: "assistant", name: qsTr("Assistant"), icon: Assistant.icon, group: "personal", after: "account", rows: [
            { label: qsTr("Models"), detail: qsTr("Gemma on this computer"),
              value: Assistant.model?.name ?? qsTr("None"), open: () => Extensions.openPage("assistant-models") },
            ...assistantExtras.map(e => ({ label: e.name, detail: e.detail, kind: "control", control: extraControl, extra: e })),
            ...(Assistant.model?.where === "local" ? [{ label: qsTr("Load the model"), kind: "choice",
              detail: Assistant.loading === "used"
                  ? qsTr("When first asked, which takes some seconds; it frees about %1 of memory after 10 minutes unused").arg(modelMemory)
                  : qsTr("Shortly after sign-in, to answer at once; it keeps about %1 of memory in use").arg(modelMemory),
              options: [[qsTr("After sign-in"), "ready"], [qsTr("When used"), "used"]],
              selected: Assistant.loading === "used" ? "used" : "ready", select: o => Assistant.setLoading(o) }] : []),
            { label: qsTr("Voice & Dictation"), detail: qsTr("The speech model for dictation and voice, and the sounds they make"),
              value: "", open: () => Extensions.openPage("assistant-voice") },
            { label: qsTr("Skills and tools"), detail: qsTr("What the assistant knows how to do, and skills of your own"),
              value: qsTr("%1 · %2").arg(qsTr("%n skill(s)", "", AssistantSkills.skills.length)).arg(qsTr("%n tool(s)", "", AssistantSkills.tools.length)),
              open: () => Extensions.openPage("assistant-skills") },
            { label: qsTr("Permissions"), detail: qsTr("What it may do without asking, and the activity log"),
              value: qsTr("%1 of %2 allowed").arg(Assistant.grants.length).arg(Object.keys(Assistant.groups).length),
              open: () => Extensions.openPage("assistant-permissions") },
            { label: qsTr("Panel"), detail: qsTr("Where the assistant's panel shows, and the edge that opens it"),
              value: AssistantSettings.docked ? qsTr("Beside the windows") : qsTr("Over the windows"),
              open: () => Extensions.openPage("assistant-panel") },
        ] }
    ]
    pages: ({
        "assistant-models": { title: qsTr("Models"), section: "assistant", component: modelsPage },
        "assistant-skills": { title: qsTr("Skills and tools"), section: "assistant", component: skillsPage },
        // When the speech model loads and frees, and the sounds of voice; dictation
        // adds its own (packages/dictation).
        "assistant-voice": { title: qsTr("Voice & Dictation"), section: "assistant", rows: [
            { label: qsTr("Sound when it hears you"), detail: qsTr("A soft sound as soon as it takes what you said, before the answer comes"),
              kind: "toggle", on: AssistantSettings.sounds, toggle: () => AssistantSettings.sounds = !AssistantSettings.sounds },
            ...(Dictation.available ? [{ label: qsTr("Load the speech model"), kind: "choice",
              detail: DictationSettings.speechModel === "ready"
                  ? qsTr("For dictation and voice: shortly after sign-in, to hear at once; it keeps about 1.1 GB of memory in use")
                  : qsTr("For dictation and voice: when first used, which takes about two seconds; it frees about 1.1 GB of memory once unused"),
              options: [[qsTr("After sign-in"), "ready"], [qsTr("When used"), "used"]],
              selected: DictationSettings.speechModel === "ready" ? "ready" : "used", select: o => DictationSettings.speechModel = o }] : []),
            ...(Dictation.available && DictationSettings.speechModel === "used" ? [{ label: qsTr("Free the speech model"), kind: "choice",
              detail: qsTr("After this long without dictation or voice"),
              options: [[qsTr("5 min"), 5], [qsTr("10 min"), 10], [qsTr("20 min"), 20], [qsTr("1 hour"), 60]],
              selected: DictationSettings.speechModelMinutes, select: o => DictationSettings.speechModelMinutes = o }] : []),
        ] },
        "assistant-panel": { title: qsTr("Panel"), section: "assistant", rows: [
            { label: qsTr("Panel beside the windows"), detail: qsTr("The assistant's panel takes its own room at the right, and windows retile beside it"),
              kind: "toggle", on: AssistantSettings.docked, toggle: () => AssistantSettings.docked = !AssistantSettings.docked },
            { label: qsTr("Right edge opens the panel"), detail: qsTr("Push the pointer against the middle of the screen's right edge"),
              kind: "toggle", on: AssistantSettings.edge, toggle: () => AssistantSettings.edge = !AssistantSettings.edge },
        ] },
        "assistant-permissions": { title: qsTr("Permissions"), section: "assistant", rows: [
            // What the assistant may do without asking; the rest asks every time.
            ...Object.keys(Assistant.groups).map(g => ({ label: Assistant.groups[g], kind: "toggle",
              detail: Assistant.grants.includes(g) ? qsTr("Without asking") : qsTr("Asks first, on its card"),
              on: Assistant.grants.includes(g), toggle: () => Assistant.grants.includes(g) ? Assistant.revoke(g) : Assistant.grant(g) })),
            { label: qsTr("Activity log"), detail: qsTr("What the assistant did and what it was allowed, kept on this computer"), kind: "choice",
              options: [[qsTr("7 days"), 7], [qsTr("30 days"), 30], [qsTr("90 days"), 90], [qsTr("Always"), 0]],
              selected: Assistant.retention, select: o => Assistant.setRetention(o) },
            { label: qsTr("Clear the activity log"), detail: qsTr("Conversations stay; delete them from the assistant's list"), value: qsTr("Clear"),
              open: () => Assistant.clearHistory() },
        ] },
    })
    // What Super alone does, beside the keyboard's other settings.
    rows: ({ keyboard: [
        { label: qsTr("Super key alone"), kind: "choice",
          detail: AssistantSettings.superKey === "Apps" ? qsTr("A tap opens the Apps menu, as Super+A does")
              : AssistantSettings.superKey === "Nothing" ? qsTr("Super works only together with other keys")
              : qsTr("A tap opens the assistant; held, it listens while you speak"),
          options: [[qsTr("Assistant"), "Assistant"], [qsTr("Apps"), "Apps"], [qsTr("Nothing"), "Nothing"]], selected: AssistantSettings.superKey,
          select: o => AssistantSettings.superKey = o },
    ] })
    surfaces: [dock, edge, voicePill]
    // Super alone: a tap opens the assistant, held it listens (Assistant.qml).
    shortcuts: ({
        "super-down": () => Assistant.key("down"),
        "super-other": () => Assistant.key("other"),
        "super-up": () => Assistant.key("up"),
    })
    // Its button opens its bubbles; from the hot corner, what was open last,
    // its bubbles there or its panel.
    items: ({ assistant: { label: qsTr("Assistant"), icon: Assistant.icon, component: barButton, panel: bubbles, keepsOpen: true,
        tap: (screen, rect) => Assistant.tap(screen, () => Shell.toggle("assistant", screen, rect, "Bottom",
            Theme.stripHeight + Theme.gap)),
        place: { bar: "dock", align: "end", order: 30 } } })
    activity: Assistant.voice !== "" ? [{ kind: "voice", listening: Assistant.voice === "listening",
        writing: Assistant.voice === "writing", level: Assistant.level }] : []
    // Dictation's Tidy up: the model writes the text again; reply hears each
    // part of what it writes (Assistant.tidied).
    provides: ({ tidy: (id, text, reply) => {
        tidyReply = reply;
        Assistant.tidy(id, text);
    } })
    property var tidyReply: null
    property Connections tidied: Connections {
        target: Assistant

        function onTidied(event: var) {
            if (extension.tidyReply)
                extension.tidyReply(event);
        }
    }
    onClickedOff: Assistant.clickedOff()

    property Component modelsPage: Component { AssistantModelsPage {} }
    property Component skillsPage: Component { AssistantSkillsPage {} }
    property Component barButton: Component { AssistantBarButton {} }
    property Component dock: Component { AssistantDock {} }
    property Component edge: Component { AssistantEdge {} }
    property Component voicePill: Component { VoicePill {} }
    property Component extraControl: Component { ExtraControl {} }
    property Component bubbles: Component { AssistantBubbles {} }
}
