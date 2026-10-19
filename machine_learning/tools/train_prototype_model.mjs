import { promises as fs } from 'node:fs';
import path from 'node:path';

const workspace = process.cwd();
const preparedRoot = path.join(workspace, 'machine_learning', 'data', 'prepared');
const modelRoot = path.join(workspace, 'machine_learning', 'models');
const manifest = JSON.parse(await fs.readFile(path.join(preparedRoot, 'manifest.json'), 'utf8'));
const prototypes = [];

for (const sample of manifest.samples) {
  const parsed = JSON.parse(await fs.readFile(path.join(preparedRoot, sample.path), 'utf8'));
  prototypes.push({ label: parsed.label, frames: parsed.frames });
}

const nearestOtherDistances = prototypes.map((prototype, index) => {
  const distances = prototypes
    .map((candidate, candidateIndex) => candidateIndex === index ? Infinity : sequenceDistance(prototype.frames, candidate.frames));
  return Math.min(...distances);
});

const model = {
  schema_version: 1,
  model_type: 'normalized_temporal_prototype',
  language: 'gsl',
  mode: 'isolated_sign',
  frame_count: manifest.frame_count,
  dimensions_per_frame: manifest.dimensions_per_frame,
  trained_at: new Date().toISOString(),
  source_signers: ['lexicon_signer_01'],
  production_ready: false,
  warning: 'Single-signer prototypes. Thresholds are provisional until unseen-signer recordings exist.',
  prototypes: prototypes.map((prototype, index) => ({
    ...prototype,
    unknown_threshold: nearestOtherDistances[index] * 0.6,
  })),
};

await fs.mkdir(modelRoot, { recursive: true });
await fs.writeFile(path.join(modelRoot, 'gsl_prototype_v1.json'), `${JSON.stringify(model)}\n`);

let pipelineMatches = 0;
for (const prototype of prototypes) {
  if (classify(prototype.frames, model).label === prototype.label) pipelineMatches += 1;
}
console.log(JSON.stringify({
  model: 'gsl_prototype_v1.json',
  labels: prototypes.length,
  pipeline_self_check: `${pipelineMatches}/${prototypes.length}`,
  accuracy_claim: 'none; unseen-signer evaluation required',
}, null, 2));

function classify(frames, trainedModel) {
  const ranked = trainedModel.prototypes
    .map((prototype) => ({
      label: prototype.label,
      distance: sequenceDistance(frames, prototype.frames),
      threshold: prototype.unknown_threshold,
    }))
    .sort((first, second) => first.distance - second.distance);
  const best = ranked[0];
  return best.distance <= best.threshold ? best : { label: 'UNKNOWN', distance: best.distance };
}

function sequenceDistance(first, second) {
  let weightedDistance = 0;
  let totalWeight = 0;
  for (let frame = 0; frame < Math.min(first.length, second.length); frame += 1) {
    for (let index = 0; index < Math.min(first[frame].length, second[frame].length); index += 3) {
      const confidence = Math.min(first[frame][index + 2], second[frame][index + 2]);
      if (confidence <= 0) continue;
      const dx = first[frame][index] - second[frame][index];
      const dy = first[frame][index + 1] - second[frame][index + 1];
      weightedDistance += Math.hypot(dx, dy) * confidence;
      totalWeight += confidence;
    }
  }
  return totalWeight === 0 ? Infinity : weightedDistance / totalWeight;
}
