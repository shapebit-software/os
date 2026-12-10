pragma Singleton
import QtQuick
import Quickshell
import qs.assistant

// The online models, for Settings > Assistant > Models: the providers, the
// ChatGPT account, and adding and removing models. What the service says of
// them comes through Assistant.qml, which holds the connection.
Singleton {
    // The online providers, by id: { name, auth: "plan" or "key", usage: its
    // page of usage }; the ChatGPT account signed in, { email }, or null; and
    // what Settings > Assistant > Models is doing: the models a provider
    // listed, by provider, each { models } or { error }; a sign-in under way;
    // and the last error of adding a model.
    property var providers: ({})
    property var chatgpt: null
    property var providerModels: ({})
    property bool signingIn
    property string signInError
    property string addError
    signal modelAdded(id: string)

    // A provider's chat models, with the key typed, or the one kept.
    function listProvider(provider: string, key: string) {
        providerModels = Object.assign({}, providerModels, { [provider]: { listing: true } });
        Assistant.request({ op: "provider-models", provider, key: key || null });
    }

    function addModel(provider: string, model: string, name: string, key: string) {
        addError = "";
        Assistant.request({ op: "add-model", provider, model, name, key: key || null });
    }

    function removeModel(id: string) {
        Assistant.request({ op: "remove-model", id });
    }

    // Continue with ChatGPT: the service gives the page, which opens in the
    // person's browser, and is told when the sign-in ends.
    function signInChatgpt() {
        signInError = "";
        signingIn = true;
        Assistant.request({ op: "chatgpt-sign-in" });
    }

    function signOutChatgpt() {
        Assistant.request({ op: "chatgpt-sign-out" });
    }

    function applySettings(event: var) {
        providers = event.providers ?? ({});
        chatgpt = event.chatgpt ?? null;
    }

    // What the service said: "provider-models", "model-added", or "chatgpt".
    function receive(event: var) {
        switch (event.event) {
        case "provider-models":
            providerModels = Object.assign({}, providerModels, { [event.provider]: event.error ? { error: event.error } : { models: event.models } });
            break;
        case "model-added":
            addError = event.error ?? "";
            if (event.id)
                modelAdded(event.id);
            break;
        case "chatgpt":
            if (event.url) {
                Qt.openUrlExternally(event.url);
            } else {
                signingIn = false;
                signInError = event.error ?? "";
            }
            break;
        }
    }
}
