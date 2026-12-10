pragma Singleton
import QtQuick
import Quickshell
import qs.assistant

// The skills and the tools, for Settings > Assistant > Skills and tools.
// What the service says of them comes through Assistant.qml, which holds the
// connection.
Singleton {
    // The skills, { name, description, temperature, instructions, own }, and
    // the actions, { name, description, risk, group }, as the model has them.
    property var skills: []
    property var tools: []
    // The answer to the last skill saved or deleted: "" or why it failed.
    property string skillError
    signal skillSaved(name: string)

    // previous: the skill's name before, when changing one.
    function saveSkill(skill: var, previous: string) {
        skillError = "";
        Assistant.request(Object.assign({ op: "save-skill", previous: previous || null }, skill));
    }

    function deleteSkill(name: string) {
        skillError = "";
        Assistant.request({ op: "delete-skill", name });
    }

    function applySettings(event: var) {
        skills = event.skills ?? [];
        tools = event.tools ?? [];
    }

    // What the service said of the last skill saved or deleted.
    function receive(event: var) {
        skillError = event.error ?? "";
        if (event.name)
            skillSaved(event.name);
    }
}
