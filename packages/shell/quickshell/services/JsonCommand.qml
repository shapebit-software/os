// A command that answers with one JSON document on its standard output, as
// the desktop's helpers do (/usr/libexec/shapebit): answered(answer) gives
// what it printed, parsed, once it ends; or null when it printed nothing, as
// when pkexec was not given the password, or what does not parse, which the
// log tells, with the command's name. Started as a Process is: running, or its
// command set and then running.
import QtQuick
import Quickshell.Io

Process {
    id: command

    signal answered(var answer)

    stdout: StdioCollector {
        onStreamFinished: {
            let answer = null;
            try {
                answer = text.trim() === "" ? null : JSON.parse(text);
            } catch (error) {
                console.warn(`${command.command[0] ?? "a command"}: no JSON answer: ${error}`);
            }
            command.answered(answer);
        }
    }
}
