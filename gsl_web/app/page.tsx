"use client";

import { useEffect, useRef, useState } from "react";
import { FilesetResolver, HandLandmarker, PoseLandmarker } from "@mediapipe/tasks-vision";

type Landmark = { x: number; y: number; visibility?: number };
type Prototype = { label: string; frames: number[][]; unknown_threshold: number };
type GslModel = { frame_count: number; prototypes: Prototype[] };
type Recognition = { label: string; confidence: number; alternatives: string[] };
const poseMap = [0, -1, 12, 14, 16, 11, 13, 15, -2, 24, 26, 28, 23, 25, 27, 5, 2, 8, 7, 31, 31, 29, 32, 32, 30];

export default function Home() {
  const videoRef = useRef<HTMLVideoElement>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const handRef = useRef<HandLandmarker | null>(null);
  const poseRef = useRef<PoseLandmarker | null>(null);
  const modelRef = useRef<GslModel | null>(null);
  const [status, setStatus] = useState("Camera is off");
  const [ready, setReady] = useState(false);
  const [recording, setRecording] = useState(false);
  const [progress, setProgress] = useState(0);
  const [result, setResult] = useState<Recognition | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [labels, setLabels] = useState<string[]>([]);
  const framesRef = useRef<number[][] | null>(null);
  const [contribute, setContribute] = useState(false);
  const [targetLabel, setTargetLabel] = useState("");
  const [captured, setCaptured] = useState(false);

  useEffect(() => () => streamRef.current?.getTracks().forEach((track) => track.stop()), []);

  async function startCamera() {
    setError(null);
    setStatus("Loading private landmark detection…");
    try {
      const [model, vision] = await Promise.all([
        fetch("/models/gsl_prototype_v2.json").then((response) => response.json()) as Promise<GslModel>,
        FilesetResolver.forVisionTasks("https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@1.0.1/wasm"),
      ]);
      modelRef.current = model;
      const uniqueLabels = [...new Set(model.prototypes.map((item) => item.label))];
      setLabels(uniqueLabels); setTargetLabel((current) => current || uniqueLabels[0]);
      handRef.current = await HandLandmarker.createFromOptions(vision, {
        baseOptions: { modelAssetPath: "https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task" },
        runningMode: "VIDEO", numHands: 2,
      });
      poseRef.current = await PoseLandmarker.createFromOptions(vision, {
        baseOptions: { modelAssetPath: "https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/1/pose_landmarker_lite.task" },
        runningMode: "VIDEO", numPoses: 1,
      });
      const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "user", width: 960, height: 720 }, audio: false });
      streamRef.current = stream;
      if (videoRef.current) { videoRef.current.srcObject = stream; await videoRef.current.play(); }
      setReady(true);
      setStatus("Ready — keep your upper body and both hands visible");
    } catch {
      setError("The camera or landmark models could not start. Allow camera access and check your connection.");
      setStatus("Camera unavailable");
    }
  }

  async function captureSign() {
    const video = videoRef.current, model = modelRef.current, hands = handRef.current, pose = poseRef.current;
    if (!video || !model || !hands || !pose) return;
    setRecording(true); setResult(null); setError(null); setStatus("Signing… move naturally, then hold your finishing position");
    const frames: number[][] = [], interval = 2500 / model.frame_count;
    for (let index = 0; index < model.frame_count; index += 1) {
      const timestamp = performance.now();
      const handResult = hands.detectForVideo(video, timestamp);
      const poseResult = pose.detectForVideo(video, timestamp);
      const size = { width: video.videoWidth || 1, height: video.videoHeight || 1 };
      frames.push(toFeatureFrame(toPixels(poseResult.landmarks[0] ?? [], size), handResult.landmarks.map((group) => toPixels(group, size)), handResult.handedness));
      setProgress(Math.round(((index + 1) / model.frame_count) * 100));
      await new Promise((resolve) => setTimeout(resolve, interval));
    }
    framesRef.current = frames; setCaptured(true);
    const recognition = classify(frames, model);
    setResult(recognition); setRecording(false);
    setStatus(recognition.label === "UNKNOWN" ? "Sign not recognized" : "Recognition complete");
  }

  function saveSample() {
    if (!framesRef.current || !targetLabel) return;
    const blob = new Blob([JSON.stringify({ label: targetLabel, frames: framesRef.current })], { type: "application/json" });
    const link = document.createElement("a");
    link.href = URL.createObjectURL(blob); link.download = `${targetLabel}_${Date.now()}.json`; link.click();
    URL.revokeObjectURL(link.href); setCaptured(false); framesRef.current = null; setStatus("Sample saved — record another or turn off contribute mode");
  }

  return <main>
    <header><div className="brandMark">CB</div><div><p className="eyebrow">ClarityBridge Labs</p><h1>Experimental GSL camera</h1></div><span className="badge">20 isolated signs</span></header>
    <section className="intro"><div><p className="eyebrow">Privacy-first prototype</p><h2>Sign to text without uploading your video</h2><p>Your camera stays in this browser. Only hand and body coordinates are compared with the experimental model.</p></div><div className="notice"><strong>Not production-ready</strong><span>One source signer per sign. Results may be wrong and must be confirmed.</span></div></section>
    <section className="workspace"><div className="cameraCard"><div className="cameraFrame"><video ref={videoRef} playsInline muted aria-label="Live camera preview" />{!ready && <div className="cameraEmpty"><span>◎</span><p>Camera preview</p></div>}<div className="guide" aria-hidden="true" />{recording && <div className="recording">● Recording {progress}%</div>}</div><p className="status" role="status">{status}</p>{error && <p className="error" role="alert">{error}</p>}{!ready ? <button className="primary" onClick={startCamera}>Enable camera</button> : <button className="primary" onClick={captureSign} disabled={recording}>{recording ? "Capturing sign…" : "Start signing"}</button>}</div>
      <aside><div className="supported"><h3>Contribute a sample</h3><label><input type="checkbox" checked={contribute} onChange={(event) => setContribute(event.target.checked)} /> Help improve recognition</label>{contribute && <><p>Choose the sign you are about to perform, record it, then save the sample file. Send saved files to whoever maintains the model.</p><select aria-label="Sign you are performing" value={targetLabel} onChange={(event) => setTargetLabel(event.target.value)}>{labels.map((label) => <option key={label} value={label}>{humanize(label)}</option>)}</select><button className="primary" onClick={saveSample} disabled={!captured || recording}>Save this recording as “{humanize(targetLabel || "sign")}”</button></>}</div><div className="resultCard" aria-live="polite"><p className="eyebrow">Recognition result</p>{!result ? <><h3>No sign captured</h3><p>Enable the camera, copy one supported sign, and select Start signing.</p></> : result.label === "UNKNOWN" ? <><h3>Unknown sign</h3><p>The movement did not safely match the starter vocabulary. Please try again.</p></> : <><h3>{humanize(result.label)}</h3><div className="confidence"><span style={{ width: `${result.confidence * 100}%` }} /></div><p>{Math.round(result.confidence * 100)}% provisional confidence</p><p className="alternatives">Other possibilities: {result.alternatives.map(humanize).join(", ")}</p><button className="speak" onClick={() => speechSynthesis.speak(new SpeechSynthesisUtterance(humanize(result.label)))}>Speak result</button></>}</div><div className="supported"><h3>Supported signs</h3><div>{labels.length ? labels.map((label) => <span key={label}>{humanize(label)}</span>) : <p>Enable the camera to load the vocabulary.</p>}</div></div></aside>
    </section><footer>Ghanaian Sign Language prototype · Human confirmation required</footer>
  </main>;
}

// Lexicon features are pixel-based; scale x and y to one shared unit.
function toPixels(points: Landmark[], size: { width: number; height: number }): Landmark[] { return points.map((point) => ({ ...point, x: point.x * size.width, y: point.y * size.height })); }
function toFeatureFrame(pose: Landmark[], handGroups: Landmark[][], handedness: Array<Array<{ categoryName: string }>>) {
  const mappedPose = poseMap.map((source) => source === -1 ? midpoint(pose[11], pose[12]) : source === -2 ? midpoint(pose[23], pose[24]) : pose[source]);
  let left: Landmark[] = [], right: Landmark[] = [];
  handGroups.forEach((group, index) => { const side = handedness[index]?.[0]?.categoryName?.toLowerCase(); if (side === "left") left = group; if (side === "right") right = group; });
  const neck = mappedPose[1] ?? { x: 0, y: 0, visibility: 0 }, scale = landmarkDistance(mappedPose[2], mappedPose[5]) || 1;
  return [...normalize(mappedPose, neck, scale), ...normalize(left, neck, scale, 21), ...normalize(right, neck, scale, 21)];
}
function normalize(points: Landmark[], origin: Landmark, scale: number, expected = 25) { return Array.from({ length: expected }, (_, index) => { const point = points[index], confidence = point?.visibility ?? (point ? 1 : 0); return confidence > .15 ? [(point.x-origin.x)/scale,(point.y-origin.y)/scale,confidence] : [0,0,0]; }).flat(); }
function midpoint(first?: Landmark, second?: Landmark): Landmark { return !first || !second ? {x:0,y:0,visibility:0} : {x:(first.x+second.x)/2,y:(first.y+second.y)/2,visibility:Math.min(first.visibility??1,second.visibility??1)}; }
function landmarkDistance(first?: Landmark, second?: Landmark) { return first && second ? Math.hypot(first.x-second.x,first.y-second.y) : 0; }
function classify(frames:number[][],model:GslModel):Recognition { const ranked=model.prototypes.map((prototype)=>({...prototype,distance:sequenceDistance(frames,prototype.frames)})).sort((a,b)=>a.distance-b.distance),best=ranked[0],threshold=Math.max(best.unknown_threshold,.18),accepted=Number.isFinite(best.distance)&&best.distance<=threshold; return {label:accepted?best.label:"UNKNOWN",confidence:accepted?Math.max(0,Math.min(1,1-best.distance/threshold)):0,alternatives:[...new Set(ranked.map((item)=>item.label).filter((label)=>label!==best.label))].slice(0,2)}; }
function sequenceDistance(first:number[][],second:number[][]) { let distance=0,weight=0; first.forEach((frame,frameIndex)=>{ for(let index=0;index<frame.length;index+=3){ const confidence=Math.min(frame[index+2],second[frameIndex]?.[index+2]??0); if(confidence<=0)continue; distance+=Math.hypot(frame[index]-second[frameIndex][index],frame[index+1]-second[frameIndex][index+1])*confidence; weight+=confidence; }}); return weight?distance/weight:Infinity; }
function humanize(label:string) { return label.toLowerCase().replaceAll("_or_"," or ").replaceAll("_"," ").replace(/^./,(letter)=>letter.toUpperCase()); }
