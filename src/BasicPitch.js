import { BasicPitch, outputToNotesPoly, noteFramesToTime } from "@spotify/basic-pitch";

export const loadModelImpl = (modelPath) => new BasicPitch(modelPath);

export const fromGraphModelImpl = (graphModelPromise) =>
  new BasicPitch(graphModelPromise);

// Run the model over one buffer of mono 22050 Hz samples, accumulating the
// frame/onset/contour activation matrices it streams out per 2-second window,
// then resolve with them collected. evaluateModel returns a Promise, so we
// hand back the resolved accumulator as the Aff's value.
export const evaluateImpl = (model, samples) =>
  new Promise((resolve, reject) => {
    const frames = [];
    const onsets = [];
    const contours = [];
    model
      .evaluateModel(
        samples,
        (f, o, c) => {
          frames.push(...f);
          onsets.push(...o);
          contours.push(...c);
        },
        () => {},
      )
      .then(() => resolve({ frames, onsets, contours }))
      .catch(reject);
  });

// Turn the raw activation matrices into discrete note events, then stamp each
// with wall-clock start/duration. Options carry the detection thresholds.
export const toNotesImpl = (activations, options) => {
  const notes = outputToNotesPoly(
    activations.frames,
    activations.onsets,
    options.onsetThreshold,
    options.frameThreshold,
    options.minNoteLength,
    options.inferOnsets,
    options.maxFrequency,
    options.minFrequency,
    options.melodiaTrick,
    options.energyTolerance,
  );
  return noteFramesToTime(notes).map((n) => ({
    pitchMidi: n.pitchMidi,
    amplitude: n.amplitude,
    startTimeSeconds: n.startTimeSeconds,
    durationSeconds: n.durationSeconds,
  }));
};

export const sampleRate = 22050;

export const withDefaultsImpl = (defaults, partial) => ({
  ...defaults,
  ...partial,
});
