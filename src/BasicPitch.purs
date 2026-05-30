module BasicPitch
  ( Model
  , GraphModel
  , ModelPath(..)
  , Activations
  , NoteEvent
  , MidiPitch(..)
  , Amplitude(..)
  , Seconds(..)
  , Options
  , defaultOptions
  , OnsetThreshold(..)
  , FrameThreshold(..)
  , MinNoteFrames(..)
  , loadModel
  , fromGraphModel
  , evaluate
  , toNotes
  , transcribe
  , pitches
  , sampleRate
  ) where

import Prelude

import Data.Array (nub, sort)
import Data.ArrayBuffer.Types (Float32Array)
import Data.Function.Uncurried (Fn2, runFn2)
import Data.Newtype (class Newtype)
import Effect (Effect)
import Effect.Aff (Aff)
import Effect.Class (liftEffect)
import Effect.Uncurried (EffectFn1, EffectFn2, runEffectFn1, runEffectFn2)
import Prim.Row (class Union)
import Promise (Promise)
import Promise.Aff (toAffE)

-- | A loaded basic-pitch model (a TensorFlow.js graph model under the hood).
foreign import data Model :: Type

-- | A raw TensorFlow.js `GraphModel`, for callers who load/cache the weights
-- | themselves (e.g. a custom IO handler) and wrap them with `fromGraphModel`.
foreign import data GraphModel :: Type

-- | Where to load the model's `model.json` from — a URL the TF.js loader
-- | accepts (an http(s) URL in the browser, or a `file://` URL in Node/Bun).
newtype ModelPath = ModelPath String

derive instance Newtype ModelPath _
derive newtype instance Eq ModelPath
derive newtype instance Show ModelPath

-- | The raw per-frame activation matrices the model streams out: note
-- | presence (`frames`), note attacks (`onsets`) and pitch contours. Feed
-- | these to `toNotes` to get discrete events.
foreign import data Activations :: Type

-- | A note the model heard: which pitch, how loud, and when.
type NoteEvent =
  { pitchMidi :: MidiPitch
  , amplitude :: Amplitude
  , startTimeSeconds :: Seconds
  , durationSeconds :: Seconds
  }

-- | A MIDI note number (A4 = 69).
newtype MidiPitch = MidiPitch Int

derive instance Newtype MidiPitch _
derive newtype instance Eq MidiPitch
derive newtype instance Ord MidiPitch
derive newtype instance Show MidiPitch

-- | A note's loudness, 0.0–1.0.
newtype Amplitude = Amplitude Number

derive instance Newtype Amplitude _
derive newtype instance Eq Amplitude
derive newtype instance Ord Amplitude
derive newtype instance Show Amplitude

-- | A duration or offset in seconds.
newtype Seconds = Seconds Number

derive instance Newtype Seconds _
derive newtype instance Eq Seconds
derive newtype instance Ord Seconds
derive newtype instance Show Seconds

-- | Minimum onset-strength for a note to start (0.0–1.0, higher = stricter).
newtype OnsetThreshold = OnsetThreshold Number

derive instance Newtype OnsetThreshold _
derive newtype instance Eq OnsetThreshold
derive newtype instance Show OnsetThreshold

-- | Minimum frame-strength for a note to continue (0.0–1.0).
newtype FrameThreshold = FrameThreshold Number

derive instance Newtype FrameThreshold _
derive newtype instance Eq FrameThreshold
derive newtype instance Show FrameThreshold

-- | Shortest note to keep, in model frames (~11.6 ms each).
newtype MinNoteFrames = MinNoteFrames Int

derive instance Newtype MinNoteFrames _
derive newtype instance Eq MinNoteFrames
derive newtype instance Show MinNoteFrames

-- | The note-extraction knobs `toNotes` passes to `outputToNotesPoly`. All
-- | optional via `defaultOptions`; the defaults mirror basic-pitch's own.
type Options =
  ( onsetThreshold :: OnsetThreshold
  , frameThreshold :: FrameThreshold
  , minNoteLength :: MinNoteFrames
  )

defaultOptions :: { | Options }
defaultOptions =
  { onsetThreshold: OnsetThreshold 0.5
  , frameThreshold: FrameThreshold 0.3
  , minNoteLength: MinNoteFrames 5
  }

-- | Load a model once and reuse it for every `evaluate`.
loadModel :: ModelPath -> Effect Model
loadModel = runEffectFn1 loadModelImpl

foreign import loadModelImpl :: EffectFn1 ModelPath Model

-- | Wrap an already-loaded TF.js `GraphModel` (resolved from a Promise) as a
-- | basic-pitch `Model` — for preloaded/cached weights or a custom IO handler.
fromGraphModel :: Promise GraphModel -> Effect Model
fromGraphModel = runEffectFn1 fromGraphModelImpl

foreign import fromGraphModelImpl :: EffectFn1 (Promise GraphModel) Model

-- | Run the model over one buffer of MONO samples at `sampleRate` (22050 Hz).
-- | basic-pitch processes a 2-second window, so feed it a recorded burst —
-- | resample mic audio to `sampleRate` first. Resolves once the whole buffer
-- | has been transcribed.
evaluate :: Model -> Float32Array -> Aff Activations
evaluate model samples = toAffE (runEffectFn2 evaluateImpl model samples)

foreign import evaluateImpl :: EffectFn2 Model Float32Array (Promise Activations)

-- | Reduce raw activations to discrete note events using the given thresholds.
toNotes :: forall p r. Union p r Options => { | p } -> Activations -> Effect (Array NoteEvent)
toNotes options activations =
  runEffectFn2 toNotesImpl activations (withDefaults defaultOptions options)

foreign import toNotesImpl :: EffectFn2 Activations FullOptions (Array NoteEvent)

-- | Evaluate then extract notes in one step (the common case).
transcribe :: forall p r. Union p r Options => { | p } -> Model -> Float32Array -> Aff (Array NoteEvent)
transcribe options model samples = do
  activations <- evaluate model samples
  toNotes options activations # liftEffect

-- | The distinct MIDI pitches in a set of note events, sorted — i.e. the chord.
pitches :: Array NoteEvent -> Array MidiPitch
pitches = nub <<< sort <<< map _.pitchMidi

-- | The sample rate basic-pitch expects, in hertz. Resample your mic audio to
-- | this before calling `evaluate`.
foreign import sampleRate :: Int

-- A fully-populated options record, after defaults fill the absent fields. The
-- JS spread in `withDefaults` produces exactly the row basic-pitch wants.
type FullOptions = { | Options }

-- | Fill the fields a caller omitted from their partial options with the
-- | defaults, via a JS object spread (the single-`Union` `Record.merge` can't).
withDefaults :: forall p r. Union p r Options => { | Options } -> { | p } -> FullOptions
withDefaults = runFn2 withDefaultsImpl

foreign import withDefaultsImpl :: forall p. Fn2 FullOptions { | p } FullOptions
