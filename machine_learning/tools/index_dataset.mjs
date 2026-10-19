import { promises as fs } from 'node:fs';
import path from 'node:path';

const workspace = process.cwd();
const dataRoot = path.join(workspace, 'machine_learning', 'data', 'gsl_lexicon');
const reportRoot = path.join(workspace, 'machine_learning', 'reports');

const labels = (await fs.readdir(dataRoot, { withFileTypes: true }))
  .filter((entry) => entry.isDirectory())
  .map((entry) => entry.name)
  .sort();

const records = [];
for (const label of labels) {
  const directory = path.join(dataRoot, label);
  const files = await fs.readdir(directory);
  const video = files.find((file) => file.toLowerCase().endsWith('.mp4'));
  const frames = files.filter((file) => file.toLowerCase().endsWith('.json')).sort();
  let peopleFrames = 0;
  let leftHandFrames = 0;
  let rightHandFrames = 0;
  let poseFrames = 0;

  for (const frame of frames) {
    const parsed = JSON.parse(await fs.readFile(path.join(directory, frame), 'utf8'));
    const person = parsed.people?.[0];
    if (!person) continue;
    peopleFrames += 1;
    if (hasDetection(person.pose_keypoints_2d)) poseFrames += 1;
    if (hasDetection(person.hand_left_keypoints_2d)) leftHandFrames += 1;
    if (hasDetection(person.hand_right_keypoints_2d)) rightHandFrames += 1;
  }

  records.push({
    label,
    video: video ? path.posix.join(label, video) : null,
    frame_count: frames.length,
    people_frame_ratio: ratio(peopleFrames, frames.length),
    pose_frame_ratio: ratio(poseFrames, frames.length),
    left_hand_frame_ratio: ratio(leftHandFrames, frames.length),
    right_hand_frame_ratio: ratio(rightHandFrames, frames.length),
  });
}

await fs.mkdir(reportRoot, { recursive: true });
await fs.writeFile(
  path.join(reportRoot, 'dataset_index.json'),
  `${JSON.stringify({ generated_at: new Date().toISOString(), labels: records }, null, 2)}\n`,
);

const summary = {
  labels: records.length,
  videos: records.filter((record) => record.video).length,
  landmark_frames: records.reduce((sum, record) => sum + record.frame_count, 0),
  labels_without_video: records.filter((record) => !record.video).map((record) => record.label),
  labels_without_landmarks: records.filter((record) => record.frame_count === 0).map((record) => record.label),
  labels_with_low_hand_detection: records
    .filter((record) => Math.max(record.left_hand_frame_ratio, record.right_hand_frame_ratio) < 0.5)
    .map((record) => record.label),
};
await fs.writeFile(
  path.join(reportRoot, 'quality_summary.json'),
  `${JSON.stringify(summary, null, 2)}\n`,
);
console.log(JSON.stringify(summary, null, 2));

function hasDetection(values = []) {
  for (let index = 2; index < values.length; index += 3) {
    if (Number(values[index]) > 0) return true;
  }
  return false;
}

function ratio(value, total) {
  return total === 0 ? 0 : Number((value / total).toFixed(4));
}
