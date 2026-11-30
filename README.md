# Labkia

**It whispers the next words when you blank.** Labkia is an iOS app for rehearsing a talk or a pitch out loud. You paste your script, start speaking, and Labkia follows along. When you go quiet mid-idea or get stuck on "uhh…", it plays only the next few words of *your own* script in your earbuds. If you stay stuck, it plays a few more words, and then the rest of the sentence. When you finish, it shows which parts you know and which parts trip you up, and builds a short warm-up from them.

Who it is for: students and founders in Mexico who blank during a class presentation or a pitch. The app's interface is in Spanish. Status: a prototype heading for TestFlight, not on the App Store yet. Product spec: [IDEA.md](IDEA.md).

## Screenshots

Real captures of the app in the iOS Simulator, taken with [`docs/design-lock/shoot.sh`](docs/design-lock/shoot.sh). They are the design-lock reference screens, launched with `-designLock`, so the scripts, dates and numbers in them are sample data, and they may lag behind the latest build.

| Scripts | Rehearsal (a cue is playing) | Progress |
|---|---|---|
| <img src="docs/design-lock/screens/home-light.png" width="240" alt="Scripts screen"> | <img src="docs/design-lock/screens/rehearsal-dark.png" width="240" alt="Rehearsal screen"> | <img src="docs/design-lock/screens/dashboard-light.png" width="240" alt="Progress dashboard"> |

## Run the demo in 5 minutes (no microphone, no API keys)

Demo mode replays a known rehearsal of Labkia's own pitch: 20 sentences, with the speaker blanking twice. It needs no microphone, no speech permission, no network, no Apple developer account, and no keys. A "Datos de muestra" (sample data) label stays on screen the whole time, so nobody mistakes it for a live voice.

### Requirements

- A Mac with **Xcode 27.2** (the version pinned in [`.xcode-version`](.xcode-version)) and an **iOS 27.2 simulator** runtime installed (Xcode → Settings → Components). Verified on macOS 26.6.
- **XcodeGen** 2.42.0 or later. The Xcode project is generated, not committed:

```bash
brew install xcodegen
```

Check both from the repository root:

```bash
bash scripts/check-tools.sh
```

Expected: `TOOLS_OK Xcode 27.2 · XcodeGen 2.49.0` (your XcodeGen version may differ).

### Steps

1. Generate the Xcode project (it writes `Labkia.xcodeproj`, which git ignores):

```bash
xcodegen generate
```

2. Pick a simulator. List the ones you have with `xcrun simctl list devices available`; this guide uses `iPhone 17`.

```bash
SIM="iPhone 17"
```

3. Build for the simulator. Simulator builds need no signing:

```bash
xcodebuild -scheme Labkia -destination "platform=iOS Simulator,name=$SIM" -derivedDataPath .build/DerivedData CODE_SIGNING_ALLOWED=NO build -quiet
```

4. Boot the simulator, then install and launch the app:

```bash
xcrun simctl boot "$SIM"; open -a Simulator
```

```bash
xcrun simctl install "$SIM" .build/DerivedData/Build/Products/Debug-iphonesimulator/Labkia.app && xcrun simctl launch "$SIM" com.labkia.app
```

(`boot` says "Unable to boot device in current state: Booted" if it is already running; that is fine.) You can also open `Labkia.xcodeproj` in Xcode, pick a simulator and press Run.

5. In the app, on the empty **Guiones** (Scripts) screen, tap **Ver demostración**. Once you have a script saved, the same action is the play button in the top bar. If you start a real rehearsal and deny the microphone, the app offers demo mode too.

What you will see, in real time (about 2.6 minutes in total):

- The current sentence highlighted, moving at the speaker's pace, with "Oración N de 20" (sentence N of 20).
- **At about 0:57**, in sentence 7, the speaker goes silent mid-sentence. The words **"al oído"** appear large with the label **"Pista corta"** (short cue), and you hear them spoken. That is the core of the product.
- At the start of the pricing section (sentence 15) the speaker blanks again, and gets a second short cue.
- The 1.2 s pause at the end of sentence 3 gets **no** cue: it is a natural pause, not a blank.
- **Salir** (exit) closes the demo at any time.

## Core tests and the detector suite

All of the logic (segmenting, aligning speech to the script, the blank detector, the cue ladder, summaries and practice plans) lives in the `LabkiaCore` Swift package. It is Foundation only, so it builds and tests on a Mac in seconds, with no simulator.

```bash
cd Packages/LabkiaCore && swift test
```

Expected last line (verified at this README's commit): `Test run with 92 tests in 23 suites passed`. A warning about the unhandled file `weights-ejemplo.json` is known and harmless.

`labkia-eval` replays every recorded timeline in `Fixtures/` through the engine and reports extra cues, blanks that got no cue, and delay compared with the expected silence. From the repository root:

```bash
swift run --package-path Packages/LabkiaCore labkia-eval --check
```

Expected: one `ok` row per timeline and `total: 8 líneas, 0 de sobra, 0 sin pista · SUITE_OK` (8 timelines, 0 extra cues, 0 missed blanks). `--check` exits with 1 if any timeline gains or loses an expected cue; `--json` prints the report as JSON, for comparing two detector configs.

The app's own tests (UI models, storage) run in a simulator dedicated to whoever runs them, which the script creates the first time:

```bash
bash scripts/test-app.sh
```

## What is measured and what is not

Measured, and reproducible with the commands above:

- 92 core tests pass, and `labkia-eval --check` gets every expected cue on all 8 fixture timelines, with no extra cues.
- The demo timeline gives exactly its two expected cues.

Not measured yet:

- **The detector thresholds are starting points, not measurements.** The silence rules in [`DetectorConfig.swift`](Packages/LabkiaCore/Sources/LabkiaCore/Models/DetectorConfig.swift) (mid-sentence: the larger of 0.9 s and 2.5 × your median pause; end of sentence: 2.0 s; stuck on filler words: 3.0 s) come from the design in IDEA §5.3. They get tuned later with the `labkia-eval` suite and real sessions on a phone.
- **The fixture timelines are synthetic.** `pitch-labkia-dos-trabas.json` is generated deterministically by [`make_pitch_timeline.py`](Fixtures/timelines/make_pitch_timeline.py) from a simulated speaker (about 130 words per minute, a 0.40 s median pause). It is not a recording of a real person, so "0 extra cues, 0 missed" says the engine follows its rules, not that it works for real voices.
- Timing on a real iPhone with real speech recognition and real earbuds has not been measured yet.
- The market figures quoted in [IDEA.md §10](IDEA.md) come from the cited sources, not from our own measurements.

To regenerate or check the demo timeline (`OK … coincide con el generador` means it matches the generator):

```bash
python3 -I Fixtures/timelines/make_pitch_timeline.py --check
```

## Running on an iPhone

Running on a device needs signing. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` (git ignores it), set your `DEVELOPMENT_TEAM`, run `xcodegen generate`, and run from Xcode. Real rehearsals use the microphone and speech recognition. These README steps were verified in the simulator only.

## Repository map

| Path | What it is |
|---|---|
| `App/` | The SwiftUI app (iOS 26+, Swift 6) |
| `Packages/LabkiaCore/` | The engine, its tests, and `labkia-eval` |
| `Fixtures/` | The demo pitch, its timeline and the detector suite ([Fixtures/README.md](Fixtures/README.md)) |
| `project.yml` | XcodeGen spec for `Labkia.xcodeproj` |
| `scripts/` | Tool check, app tests, archive and privacy checks |
| `docs/` | Design lock, demo checklist, infrastructure and the iOS guide |
