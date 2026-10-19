"""Experimental GSL video recognition API for the ClarityBridge Flutter app.

Accepts a short video (multipart field "video"), extracts pose and hand
landmarks with MediaPipe, converts them to the same normalized 48-frame
OpenPose-style features used by machine_learning/tools/prepare_features.mjs,
and compares them with the prototype model.

    python machine_learning/api/video_server.py            # port 8787
    GSL_API_PORT=9000 python machine_learning/api/video_server.py

Dependencies: mediapipe, opencv-python, numpy (no web framework needed).
"""
import json
import os
import tempfile
from email.parser import BytesParser
from email.policy import HTTP
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import cv2
import mediapipe as mp
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
# Prefer the retrained model (tools/build_model.py) when it exists.
MODEL_PATH = next(
    path
    for path in (ROOT / "models" / "gsl_prototype_v2.json", ROOT / "models" / "gsl_prototype_v1.json")
    if path.exists()
)
PORT = int(os.environ.get("GSL_API_PORT", "8787"))
API_KEY = os.environ.get("GSL_API_KEY", "")
MAX_BYTES = 40_000_000
MIN_THRESHOLD = 0.18  # mirrors the browser recognizer in gsl_web

# BODY_25 index -> MediaPipe pose index (-1 neck, -2 mid-hip are midpoints).
POSE_MAP = [0, -1, 12, 14, 16, 11, 13, 15, -2, 24, 26, 28, 23, 25, 27, 5, 2, 8, 7, 31, 31, 29, 32, 32, 30]
# Left/right pairs in BODY_25, used to test mirrored recordings.
POSE_SWAP = [(2, 5), (3, 6), (4, 7), (9, 12), (10, 13), (11, 14), (15, 16), (17, 18), (19, 22), (20, 23), (21, 24)]

MODEL = json.loads(MODEL_PATH.read_text(encoding="utf8"))
FRAME_COUNT = MODEL["frame_count"]
LABELS = [p["label"] for p in MODEL["prototypes"]]
PROTOTYPES = np.array([p["frames"] for p in MODEL["prototypes"]], dtype=np.float32)
THRESHOLDS = np.array([p["unknown_threshold"] for p in MODEL["prototypes"]], dtype=np.float32)


def humanize(label: str) -> str:
    text = label.lower().replace("_or_", " or ").replace("_", " ")
    return text[:1].upper() + text[1:]


def _points(landmarks, count, use_visibility, size):
    # Scale to pixels: the lexicon features are pixel-based, so x and y must
    # share one unit or distances depend on the video's aspect ratio.
    if landmarks is None:
        return [None] * count
    width, height = size
    return [
        (p.x * width, p.y * height, p.visibility if use_visibility else 1.0)
        for p in landmarks.landmark
    ][:count]


def _mid(a, b):
    if a is None or b is None:
        return None
    return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, min(a[2], b[2]))


def _normalize(points, origin, scale, expected):
    out = []
    for i in range(expected):
        p = points[i] if i < len(points) else None
        if p is not None and p[2] > 0.15 and origin is not None:
            out += [(p[0] - origin[0]) / scale, (p[1] - origin[1]) / scale, p[2]]
        else:
            out += [0.0, 0.0, 0.0]
    return out


def feature_frame(result, size) -> list[float] | None:
    """Convert a MediaPipe Holistic result into one 201-value feature frame."""
    pose = _points(result.pose_landmarks, 33, True, size)
    if all(p is None for p in pose):
        return None
    mapped = []
    for source in POSE_MAP:
        if source == -1:
            mapped.append(_mid(pose[11], pose[12]))
        elif source == -2:
            mapped.append(_mid(pose[23], pose[24]))
        else:
            mapped.append(pose[source])
    neck = mapped[1]
    if neck is None:
        return None
    shoulders = (mapped[2], mapped[5])
    scale = 1.0
    if shoulders[0] and shoulders[1]:
        scale = float(np.hypot(shoulders[0][0] - shoulders[1][0], shoulders[0][1] - shoulders[1][1])) or 1.0
    left = _points(result.left_hand_landmarks, 21, False, size)
    right = _points(result.right_hand_landmarks, 21, False, size)
    return (
        _normalize(mapped, neck, scale, 25)
        + _normalize(left, neck, scale, 21)
        + _normalize(right, neck, scale, 21)
    )


def extract_frames(video_path: str) -> np.ndarray:
    capture = cv2.VideoCapture(video_path)
    frames = []
    holistic = mp.solutions.holistic.Holistic(
        static_image_mode=False, model_complexity=1, min_detection_confidence=0.5
    )
    try:
        while True:
            ok, image = capture.read()
            if not ok:
                break
            h, w = image.shape[:2]
            if max(h, w) > 720:  # keep processing fast for phone recordings
                factor = 720 / max(h, w)
                image = cv2.resize(image, (int(w * factor), int(h * factor)))
            result = holistic.process(cv2.cvtColor(image, cv2.COLOR_BGR2RGB))
            frames.append(feature_frame(result, (image.shape[1], image.shape[0])))
    finally:
        holistic.close()
        capture.release()
    return frames


def trim_and_resample(frames: list) -> np.ndarray | None:
    hands_seen = [
        f is not None and any(f[i + 2] > 0 for i in range(75, 201, 3)) for f in frames
    ]
    if not any(hands_seen):
        return None
    start = hands_seen.index(True)
    end = len(hands_seen) - 1 - hands_seen[::-1].index(True)
    kept = [f if f is not None else [0.0] * 201 for f in frames[start : end + 1]]
    indices = [round(i * (len(kept) - 1) / max(1, FRAME_COUNT - 1)) for i in range(FRAME_COUNT)]
    return np.array([kept[i] for i in indices], dtype=np.float32)


def mirror(sequence: np.ndarray) -> np.ndarray:
    flipped = sequence.copy()
    for frame in flipped:
        xs = frame.reshape(-1, 3)
        xs[:, 0] = np.where(xs[:, 2] > 0, -xs[:, 0], 0)
        body, left, right = xs[:25].copy(), xs[25:46].copy(), xs[46:].copy()
        for a, b in POSE_SWAP:
            body[[a, b]] = body[[b, a]]
        frame[:] = np.concatenate([body, right, left]).reshape(-1)
    return flipped


def distances(sequence: np.ndarray) -> np.ndarray:
    """Confidence-weighted mean landmark distance to every prototype."""
    query = sequence.reshape(FRAME_COUNT, -1, 3)
    protos = PROTOTYPES.reshape(len(LABELS), FRAME_COUNT, -1, 3)
    conf = np.minimum(query[None, :, :, 2], protos[:, :, :, 2])
    dist = np.hypot(query[None, :, :, 0] - protos[:, :, :, 0], query[None, :, :, 1] - protos[:, :, :, 1])
    weight = conf.sum(axis=(1, 2))
    total = (dist * conf).sum(axis=(1, 2))
    return np.where(weight > 0, total / np.maximum(weight, 1e-9), np.inf)


def recognize(sequence: np.ndarray) -> dict:
    best_dist = None
    for candidate in (sequence, mirror(sequence)):  # handle mirrored front cameras
        d = distances(candidate)
        if best_dist is None or d.min() < best_dist.min():
            best_dist = d
    order = np.argsort(best_dist)
    top = int(order[0])
    threshold = max(float(THRESHOLDS[top]), MIN_THRESHOLD)
    accepted = bool(np.isfinite(best_dist[top]) and best_dist[top] <= threshold)
    return {
        "text": humanize(LABELS[top]) if accepted else "Unknown sign",
        "gloss": LABELS[top] if accepted else "UNKNOWN",
        "confidence": max(0.0, min(1.0, 1 - float(best_dist[top]) / threshold)) if accepted else 0.0,
        "alternatives": alternatives(order, top),
        "experimental": True,
    }


def alternatives(order, top: int) -> list[str]:
    seen = {LABELS[top]}
    out = []
    for i in order:
        if LABELS[int(i)] not in seen:
            seen.add(LABELS[int(i)])
            out.append(humanize(LABELS[int(i)]))
        if len(out) == 2:
            break
    return out


def recognize_video(video_path: str) -> dict:
    sequence = trim_and_resample(extract_frames(video_path))
    if sequence is None:
        return {
            "text": "No hands detected",
            "gloss": "UNKNOWN",
            "confidence": 0.0,
            "alternatives": [],
            "experimental": True,
        }
    return recognize(sequence)


class Handler(BaseHTTPRequestHandler):
    def _json(self, status: int, payload: dict):
        body = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/health":
            self._json(200, {"status": "ok", "language": "gsl", "signs": len(set(LABELS)), "prototypes": len(LABELS), "model": MODEL_PATH.name, "production_ready": False})
        else:
            self._json(404, {"error": "Not found"})

    def do_POST(self):
        if self.path not in ("/recognize", "/recognize-video"):
            return self._json(404, {"error": "Not found"})
        if API_KEY and self.headers.get("Authorization") != f"Bearer {API_KEY}":
            return self._json(401, {"error": "Unauthorized"})
        length = int(self.headers.get("Content-Length") or 0)
        if not 0 < length <= MAX_BYTES:
            return self._json(413, {"error": "Video is missing or too large"})
        raw = self.rfile.read(length)
        message = BytesParser(policy=HTTP).parsebytes(
            b"Content-Type: " + self.headers["Content-Type"].encode() + b"\r\n\r\n" + raw
        )
        video = next(
            (part.get_payload(decode=True) for part in message.iter_parts() if part.get_param("name", header="content-disposition") == "video"),
            None,
        )
        if not video:
            return self._json(400, {"error": 'Send the clip as multipart field "video"'})
        with tempfile.NamedTemporaryFile(suffix=".mp4", delete=False) as handle:
            handle.write(video)
        try:
            self._json(200, recognize_video(handle.name))
        except Exception as error:  # noqa: BLE001 - report any decode failure to the client
            self._json(500, {"error": str(error)})
        finally:
            os.unlink(handle.name)

    def log_message(self, fmt, *args):
        print("%s - %s" % (self.address_string(), fmt % args))


if __name__ == "__main__":
    print(f"Experimental GSL video API on http://0.0.0.0:{PORT} ({len(set(LABELS))} signs, {len(LABELS)} prototypes, {MODEL_PATH.name})")
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
