# purescript-basic-pitch

PureScript FFI bindings to [`@spotify/basic-pitch`](https://github.com/spotify/basic-pitch-ts) — a small TensorFlow.js model that transcribes audio into polyphonic note events (a whole chord at once, unlike monophonic pitch detection).

```purescript
model <- loadModel (ModelPath "/model/model.json")   -- once
notes <- transcribe defaultOptions model samples      -- per recorded burst
chord = pitches notes                                 -- :: Array MidiPitch
```

`samples` must be MONO `Float32Array` at `sampleRate` (22050 Hz). basic-pitch
processes a 2-second window, so feed it a recorded burst — resample mic audio to
`sampleRate` first.

```bash
bun install
spago test
```
