module Test.Main where

import Prelude

import BasicPitch (Amplitude(..), GraphModel, MidiPitch(..), NoteEvent, defaultOptions, fromGraphModel, pitches, sampleRate, transcribe)
import Data.Array (all, length, (..))
import Data.ArrayBuffer.Typed (fromArray)
import Data.ArrayBuffer.Types (Float32Array)
import Data.Float32 (fromNumber')
import Data.Int (toNumber)
import Data.Newtype (un)
import Data.Number (pi, sin)
import Effect (Effect)
import Effect.Aff (Aff)
import Effect.Class (liftEffect)
import Promise (Promise)
import Test.Spec (describe, it)
import Test.Spec.Assertions (shouldEqual, shouldSatisfy)
import Test.Spec.Reporter.Console (consoleReporter)
import Test.Spec.Runner.Node (runSpecAndExitProcess)

main :: Effect Unit
main = runSpecAndExitProcess [ consoleReporter ] do
  describe "BasicPitch" do
    it "exposes the model's 22050 Hz sample rate" do
      sampleRate `shouldEqual` 22050
    it "transcribes a C major triad to the chord [C4, E4, G4]" do
      notes <- transcribeTriad
      pitches notes `shouldEqual` map MidiPitch [ 60, 64, 67 ]
    it "gives every note a positive amplitude" do
      notes <- transcribeTriad
      length notes `shouldSatisfy` (_ >= 3)
      all loud notes `shouldEqual` true

loud :: NoteEvent -> Boolean
loud note = un Amplitude note.amplitude > 0.0

transcribeTriad :: Aff (Array NoteEvent)
transcribeTriad = do
  model <- (loadGraphFromDisk >>= fromGraphModel) # liftEffect
  samples <- triadSamples # liftEffect
  transcribe defaultOptions model samples

-- | Two seconds of a synthesised C major triad (C4 + E4 + G4) at the model's
-- | sample rate — the headless stand-in for someone playing the chord.
triadSamples :: Effect Float32Array
triadSamples = fromArray (map mix (0 .. (sampleCount - 1)))
  where
  mix i = fromNumber' ((tone 261.63 i + tone 329.63 i + tone 392.0 i) / 3.0 * 0.8)
  tone frequency i = sin (2.0 * pi * frequency * toNumber i / toNumber sampleRate)

sampleCount :: Int
sampleCount = sampleRate * 2

foreign import loadGraphFromDisk :: Effect (Promise GraphModel)
