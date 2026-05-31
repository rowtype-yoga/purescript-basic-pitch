module BasicPitch.Cdn
  ( CdnModel
  , CdnSources
  , esmSources
  , loadModel
  , evaluateFrames
  , backend
  ) where

import Prelude

import Effect (Effect)
import Effect.Aff (Aff)
import Effect.Uncurried (EffectFn2, runEffectFn2)
import Promise (Promise)
import Promise.Aff (toAffE)

-- | A basic-pitch model loaded from a CDN at runtime — see `loadModel`. Distinct
-- | from `BasicPitch.Model` so importing this module pulls in NO static
-- | `@spotify/basic-pitch` dependency (it would otherwise be bundled).
foreign import data CdnModel :: Type

-- | The ES-module URLs to import basic-pitch and TensorFlow.js from at runtime.
type CdnSources = { basicPitch :: String, tfjs :: String }

-- | Sensible defaults: esm.sh-hosted basic-pitch 1.0.1 and tfjs 4.22.0.
esmSources :: CdnSources
esmSources =
  { basicPitch: "https://esm.sh/@spotify/basic-pitch@1.0.1"
  , tfjs: "https://esm.sh/@tensorflow/tfjs@4.22.0"
  }

-- | Load basic-pitch + tfjs from a CDN at runtime (a dynamic `import()` the bundler
-- | leaves alone — useful when a bundler chokes trying to bundle tfjs into the
-- | client), then load the model from `modelPath` (a URL to its `model.json`).
-- | Prefers the WebGL backend. The result is cached weights ready for inference.
loadModel :: CdnSources -> String -> Aff CdnModel
loadModel sources modelPath = toAffE (runEffectFn2 loadModelImpl sources modelPath)

foreign import loadModelImpl :: EffectFn2 CdnSources String (Promise CdnModel)

-- | Transcribe one buffer of mono samples (at 22050 Hz) to its frame-activation
-- | matrix — rows of 88 pitch activations (MIDI 21–108), ~11.6 ms per row. For
-- | streaming peak-pick detection on short windows, rather than full note events.
evaluateFrames :: CdnModel -> Array Number -> Aff (Array (Array Number))
evaluateFrames model samples = toAffE (runEffectFn2 evaluateFramesImpl model samples)

foreign import evaluateFramesImpl :: EffectFn2 CdnModel (Array Number) (Promise (Array (Array Number)))

-- | The TensorFlow.js backend the last-loaded model is running on (e.g. `"webgl"`),
-- | or `"?"` if it couldn't be determined — handy for a debug readout.
foreign import backend :: Effect String
