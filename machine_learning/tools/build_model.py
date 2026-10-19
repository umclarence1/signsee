"""Build models/gsl_prototype_v2.json from every available sample.

Sources (all optional except the first):
  1. data/prepared/*.json          OpenPose features from the lexicon (one signer)
  2. lexicon videos                the same starter clips, re-extracted with MediaPipe
                                   so training matches what the app produces
  3. data/recordings/<LABEL>/*.mp4 short clips of other signers (phone videos work)
  4. data/recordings/**/*.json    samples saved by the gsl_web "Contribute" mode (label inside)

    python machine_learning/tools/build_model.py

Extracted features are cached in data/mediapipe/, so re-runs only process new
clips. The unknown-sign threshold of each prototype is 0.6 x its distance to the
nearest prototype of a different sign.
"""
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "api"))
import video_server as vs  # noqa: E402  (loads MediaPipe; model file only for its constants)

PREPARED = ROOT / "data" / "prepared"
LEXICON = ROOT / "data" / "gsl_lexicon"
RECORDINGS = ROOT / "data" / "recordings"
CACHE = ROOT / "data" / "mediapipe"
OUT = ROOT / "models" / "gsl_prototype_v2.json"
VOCAB = json.loads((ROOT / "config" / "starter_vocabulary.json").read_text(encoding="utf8"))["labels"]


def video_features(video: Path, cache_name: str):
    cache = CACHE / f"{cache_name}.json"
    if cache.exists():
        return np.array(json.loads(cache.read_text(encoding="utf8"))["frames"], dtype=np.float32)
    sequence = vs.trim_and_resample(vs.extract_frames(str(video)))
    if sequence is None:
        print(f"  skipped (no hands detected): {video}")
        return None
    CACHE.mkdir(parents=True, exist_ok=True)
    cache.write_text(json.dumps({"frames": sequence.tolist()}), encoding="utf8")
    return sequence


def collect():
    samples = []  # (label, source, frames)
    for label in VOCAB:
        prepared = PREPARED / f"{label}.json"
        if prepared.exists():
            frames = np.array(json.loads(prepared.read_text(encoding="utf8"))["frames"], dtype=np.float32)
            samples.append((label, "lexicon-openpose", frames))
        clip = LEXICON / label / f"{label}.mp4"
        if clip.exists():
            frames = video_features(clip, f"{label}__lexicon")
            if frames is not None:
                samples.append((label, "lexicon-mediapipe", frames))
    if RECORDINGS.exists():
        for clip in sorted(p for p in RECORDINGS.rglob("*") if p.suffix.lower() in (".mp4", ".mov", ".webm")):
            label = clip.parent.name.upper()  # recordings/<LABEL>/clip.mp4
            if label not in VOCAB:
                print(f"  ignoring clip outside a <LABEL> folder: {clip}")
                continue
            frames = video_features(clip, f"{label}__rec_{clip.stem}")
            if frames is not None:
                samples.append((label, f"recording:{clip.name}", frames))
        for export in sorted(RECORDINGS.rglob("*.json")):  # exported by gsl_web; label is inside
            data = json.loads(export.read_text(encoding="utf8"))
            for index, item in enumerate(data if isinstance(data, list) else [data]):
                frames = np.array(item["frames"], dtype=np.float32)
                if item.get("label") in VOCAB and frames.shape == (vs.FRAME_COUNT, 201):
                    samples.append((item["label"], f"export:{export.name}#{index}", frames))
    return samples


def pairwise(stack: np.ndarray) -> np.ndarray:
    """Weighted mean landmark distance between every pair of samples."""
    n = len(stack)
    q = stack.reshape(n, vs.FRAME_COUNT, -1, 3)
    out = np.full((n, n), np.inf, dtype=np.float32)
    for i in range(n):
        conf = np.minimum(q[i][None, :, :, 2], q[:, :, :, 2])
        dist = np.hypot(q[i][None, :, :, 0] - q[:, :, :, 0], q[i][None, :, :, 1] - q[:, :, :, 1])
        weight = conf.sum(axis=(1, 2))
        out[i] = np.where(weight > 0, (dist * conf).sum(axis=(1, 2)) / np.maximum(weight, 1e-9), np.inf)
    return out


def main():
    samples = collect()
    labels = [s[0] for s in samples]
    stack = np.stack([s[2] for s in samples])
    dist = pairwise(stack)
    other = np.array([[a != b for b in labels] for a in labels])
    nearest_other = np.where(other, dist, np.inf).min(axis=1)

    model = {
        "schema_version": 2,
        "model_type": "normalized_temporal_prototype",
        "language": "gsl",
        "mode": "isolated_sign",
        "frame_count": vs.FRAME_COUNT,
        "dimensions_per_frame": 201,
        "trained_at": datetime.now(timezone.utc).isoformat(),
        "sources": sorted({s[1].split(":")[0].split("#")[0] for s in samples}),
        "production_ready": False,
        "warning": "Prototype matcher. Thresholds are provisional until validated on unseen signers.",
        "prototypes": [
            {"label": label, "source": source, "frames": frames.round(5).tolist(), "unknown_threshold": float(0.6 * nearest_other[i])}
            for i, (label, source, frames) in enumerate(samples)
        ],
    }
    OUT.write_text(json.dumps(model), encoding="utf8")
    print(f"Wrote {OUT.name}: {len(samples)} prototypes, {len(set(labels))} signs")

    outside = [i for i, s in enumerate(samples) if s[1].startswith(("recording", "export"))]
    if not outside:
        print("No outside recordings yet: add clips to data/recordings/<LABEL>/ to measure accuracy.")
        return
    hits = 0
    for i in outside:  # leave the sample itself out, then classify it
        row = dist[i].copy()
        row[i] = np.inf
        hits += labels[int(row.argmin())] == labels[i]
    print(f"Leave-one-out on outside recordings: {hits}/{len(outside)} correct")


if __name__ == "__main__":
    main()
