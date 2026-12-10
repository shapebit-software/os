# Speech

What is said, written down on the computer: the package `shapebit-speech`,
for dictation, the assistant's voice, and captions. It only turns speech into
words; where they go is for whoever asks.

- [hear](hearing/main.rs), Rust, hears the microphone and says what was said, as JSON
  lines: [dictation](../dictation/README.md) and the assistant run it.
- [speech-engine](engine/main.rs), Rust, writes speech down with Parakeet, an
  [extra](../extras/README.md), through the C API of sherpa-onnx (an external
  package, [sherpa-onnx/](../../third-party/sherpa-onnx/)), and hears when the person is done
  with Smart Turn, through ONNX Runtime's. It runs as its own user service,
  `shapebit-speech-model.service`, so that everything that hears shares one loaded
  model; captions (accessibility) reach it directly. Its build needs
  sherpa-onnx's development files; the tests build it with made-up models
  ([fake.rs](engine/fake.rs), `make fake-engine`).

## Rules

- Audio stays on the computer, in the runtime directory, and is dropped when
  the recording ends.
- Each phrase is written down once, when it ends, so nothing keeps the
  computer busy while the person speaks.
- How long the model stays loaded is a dictation setting
  (`~/.config/shapebit/dictation.json`), which the engine reads.
