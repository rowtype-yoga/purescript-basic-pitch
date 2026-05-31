// Runtime-CDN basic-pitch loader. Deliberately has NO static import of
// @spotify/basic-pitch or @tensorflow/tfjs — they're fetched with a dynamic
// import() the bundler is told to ignore. This is what lets a client bundler
// (e.g. Turbopack) avoid choking on tfjs's megabytes; the browser fetches the
// pre-bundled ESM directly. The model is the consumer's to cache (load once).

const cdnImport = (url) => import(/* webpackIgnore: true */ /* @vite-ignore */ url);

let backendLabel = "?";

export const loadModelImpl = (sources, modelPath) =>
  (async () => {
    const bp = await cdnImport(sources.basicPitch);
    try {
      const tf = await cdnImport(sources.tfjs);
      await tf.ready();
      backendLabel = tf.getBackend();
    } catch (e) {
      backendLabel = "?";
    }
    const model = new bp.BasicPitch(modelPath);
    await model.model;
    return model;
  })();

export const backend = () => backendLabel;

export const evaluateFramesImpl = (model, samples) =>
  new Promise((resolve, reject) => {
    const frames = [];
    model
      .evaluateModel(
        Float32Array.from(samples),
        (f) => { for (const row of f) frames.push(Array.from(row)); },
        () => {},
      )
      .then(() => resolve(frames))
      .catch(reject);
  });
