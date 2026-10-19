# ClarityBridge GSL model workspace

This workspace builds an isolated-sign Ghanaian Sign Language recognizer from
OpenPose sequences. It runs on Windows and does not require macOS.

Raw videos, landmarks, recordings, reports, and trained models are ignored by
Git. The source lexicon contains one signer and one clip per label, so it is
useful for bootstrapping but cannot establish production accuracy.

## Commands

```powershell
node machine_learning/tools/index_dataset.mjs
node machine_learning/tools/prepare_features.mjs
```

The selected vocabulary is in `config/starter_vocabulary.json`. Prepared
features use 48 frames with pose and both-hand landmarks, normalized around the
shoulders. Missing detections remain zero with confidence zero.

## Release requirement

Do not distribute a model derived from the downloaded lexicon in the commercial
app until the original rights holders confirm commercial model-training and
distribution rights in writing.

## Running the camera recognition API

The Flutter camera panel uploads a short video clip. `api/video_server.py`
extracts MediaPipe pose and hand landmarks, converts them to the prepared
feature format, and matches them against `models/gsl_prototype_v1.json`.

```powershell
pip install mediapipe opencv-python numpy
python machine_learning/api/video_server.py        # http://0.0.0.0:8787
```

Run the app against it (use the PC's LAN IP for a physical phone, or
`10.0.2.2` for the Android emulator):

```powershell
flutter run --dart-define=GSL_RECOGNITION_URL=http://192.168.1.10:8787/recognize
```

Set `GSL_API_KEY` on both sides to require a bearer token. The mirrored clip is
also tested, so front-camera mirroring does not matter. Recognition covers only
the 20 starter signs and is experimental (one signer). The dictionary in the app
has 170+ sign videos.

## Improving recognition with more signers

Recognition only gets better with recordings of *other people* signing.

1. Collect clips: put phone videos in `machine_learning/data/recordings/<LABEL>/`
   (for example `data/recordings/WATER/ama_1.mp4`), or open the `gsl_web` page,
   tick "Help improve recognition", record a sign and save the sample file into
   `data/recordings/`.
2. Run `python machine_learning/tools/build_model.py`. It writes
   `models/gsl_prototype_v2.json` (used by `video_server.py`) and prints a
   leave-one-out score on the outside recordings.
3. Copy the model to `gsl_web/public/models/` for the browser page.

Aim for at least 5 recordings from 3+ people per sign before trusting results.
Only record people who have agreed to it.
