import { promises as fs } from 'node:fs';
import path from 'node:path';

const frameTarget = 48;
const workspace = process.cwd();
const mlRoot = path.join(workspace, 'machine_learning');
const dataRoot = path.join(mlRoot, 'data', 'gsl_lexicon');
const outputRoot = path.join(mlRoot, 'data', 'prepared');
const vocabulary = JSON.parse(
  await fs.readFile(path.join(mlRoot, 'config', 'starter_vocabulary.json'), 'utf8'),
);

await fs.mkdir(outputRoot, { recursive: true });
const samples = [];
for (const label of vocabulary.labels) {
  const directory = path.join(dataRoot, label);
  const frameFiles = (await fs.readdir(directory))
    .filter((file) => file.endsWith('.json'))
    .sort();
  const sourceFrames = [];
  for (const file of frameFiles) {
    const parsed = JSON.parse(await fs.readFile(path.join(directory, file), 'utf8'));
    sourceFrames.push(normalizePerson(parsed.people?.[0]));
  }
  const features = resample(sourceFrames, frameTarget);
  const relativePath = `${label}.json`;
  await fs.writeFile(
    path.join(outputRoot, relativePath),
    `${JSON.stringify({ label, signer_id: 'lexicon_signer_01', frames: features })}\n`,
  );
  samples.push({ label, signer_id: 'lexicon_signer_01', path: relativePath, frames: frameTarget });
}

await fs.writeFile(
  path.join(outputRoot, 'manifest.json'),
  `${JSON.stringify({
    schema_version: 1,
    language: 'gsl',
    feature_order: 'pose25_leftHand21_rightHand21_each_xyc',
    dimensions_per_frame: 201,
    frame_count: frameTarget,
    samples,
    warning: 'One source signer only. Do not report generalization accuracy.',
  }, null, 2)}\n`,
);
console.log(`Prepared ${samples.length} labels at ${frameTarget} frames each.`);

function normalizePerson(person) {
  if (!person) return Array(201).fill(0);
  const pose = person.pose_keypoints_2d ?? Array(75).fill(0);
  const left = person.hand_left_keypoints_2d ?? Array(63).fill(0);
  const right = person.hand_right_keypoints_2d ?? Array(63).fill(0);
  const neck = point(pose, 1);
  const leftShoulder = point(pose, 5);
  const rightShoulder = point(pose, 2);
  const origin = neck.confidence > 0 ? neck : { x: 0, y: 0, confidence: 0 };
  const shoulderDistance = distance(leftShoulder, rightShoulder);
  const scale = shoulderDistance > 1 ? shoulderDistance : 1;
  return [...normalize(pose, origin, scale), ...normalize(left, origin, scale), ...normalize(right, origin, scale)];
}

function normalize(values, origin, scale) {
  const normalized = [];
  for (let index = 0; index < values.length; index += 3) {
    const confidence = Number(values[index + 2] ?? 0);
    if (confidence <= 0) normalized.push(0, 0, 0);
    else normalized.push(
      (Number(values[index]) - origin.x) / scale,
      (Number(values[index + 1]) - origin.y) / scale,
      confidence,
    );
  }
  return normalized;
}

function point(values, index) {
  return {
    x: Number(values[index * 3] ?? 0),
    y: Number(values[index * 3 + 1] ?? 0),
    confidence: Number(values[index * 3 + 2] ?? 0),
  };
}

function distance(first, second) {
  if (first.confidence <= 0 || second.confidence <= 0) return 0;
  return Math.hypot(first.x - second.x, first.y - second.y);
}

function resample(frames, count) {
  if (frames.length === 0) return Array.from({ length: count }, () => Array(201).fill(0));
  return Array.from({ length: count }, (_, index) => {
    const sourceIndex = Math.round((index * (frames.length - 1)) / Math.max(1, count - 1));
    return frames[sourceIndex];
  });
}
