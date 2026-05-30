import * as tf from "@tensorflow/tfjs";
import { createRequire } from "module";
import fs from "fs";
import path from "path";

// Load the model that ships inside @spotify/basic-pitch straight off disk into
// a TF.js GraphModel. Node's fetch can't read file:// URLs (the browser path
// the library normally takes), so the test hands the weights in via memory.
const require = createRequire(import.meta.url);

export const loadGraphFromDisk = () => {
  const modelJsonPath = require.resolve("@spotify/basic-pitch/model/model.json");
  const dir = path.dirname(modelJsonPath);
  const spec = JSON.parse(fs.readFileSync(modelJsonPath, "utf8"));
  const manifest = spec.weightsManifest[0];
  const bin = fs.readFileSync(path.join(dir, manifest.paths[0]));
  const handler = tf.io.fromMemory({
    modelTopology: spec.modelTopology,
    weightSpecs: manifest.weights,
    weightData: bin.buffer.slice(bin.byteOffset, bin.byteOffset + bin.byteLength),
  });
  return tf.loadGraphModel(handler);
};
