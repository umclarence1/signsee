import { createServer } from 'node:http';
import { promises as fs } from 'node:fs';
import path from 'node:path';

const port = Number(process.env.GSL_API_PORT ?? 8787);
const modelPath = path.join(process.cwd(), 'machine_learning', 'models', 'gsl_prototype_v1.json');
const model = JSON.parse(await fs.readFile(modelPath, 'utf8'));

createServer(async (request, response) => {
  response.setHeader('Content-Type', 'application/json');
  if (request.method === 'GET' && request.url === '/health') {
    response.end(JSON.stringify({ status: 'ok', language: 'gsl', production_ready: false }));
    return;
  }
  if (request.method !== 'POST' || request.url !== '/recognize-landmarks') {
    response.statusCode = 404;
    response.end(JSON.stringify({ error: 'Not found' }));
    return;
  }
  try {
    const payload = JSON.parse(await readBody(request));
    if (!Array.isArray(payload.frames) || payload.frames.length !== model.frame_count) {
      throw new Error(`frames must contain ${model.frame_count} normalized frames`);
    }
    const ranked = model.prototypes
      .map((prototype) => ({
        label: prototype.label,
        distance: sequenceDistance(payload.frames, prototype.frames),
        threshold: prototype.unknown_threshold,
      }))
      .sort((first, second) => first.distance - second.distance);
    const best = ranked[0];
    const accepted = best.distance <= best.threshold;
    const confidence = accepted ? Math.max(0, Math.min(1, 1 - best.distance / best.threshold)) : 0;
    response.end(JSON.stringify({
      text: accepted ? humanize(best.label) : 'Unknown sign',
      gloss: accepted ? best.label : 'UNKNOWN',
      confidence,
      experimental: true,
    }));
  } catch (error) {
    response.statusCode = 400;
    response.end(JSON.stringify({ error: error.message }));
  }
}).listen(port, '127.0.0.1', () => {
  console.log(`Experimental GSL landmark API listening on http://127.0.0.1:${port}`);
});

async function readBody(request) {
  const chunks = [];
  let size = 0;
  for await (const chunk of request) {
    size += chunk.length;
    if (size > 10_000_000) throw new Error('Request body is too large');
    chunks.push(chunk);
  }
  return Buffer.concat(chunks).toString('utf8');
}

function sequenceDistance(first, second) {
  let weightedDistance = 0;
  let totalWeight = 0;
  for (let frame = 0; frame < Math.min(first.length, second.length); frame += 1) {
    for (let index = 0; index < Math.min(first[frame].length, second[frame].length); index += 3) {
      const confidence = Math.min(first[frame][index + 2], second[frame][index + 2]);
      if (confidence <= 0) continue;
      weightedDistance += Math.hypot(
        first[frame][index] - second[frame][index],
        first[frame][index + 1] - second[frame][index + 1],
      ) * confidence;
      totalWeight += confidence;
    }
  }
  return totalWeight === 0 ? Infinity : weightedDistance / totalWeight;
}

function humanize(label) {
  return label.toLowerCase().replaceAll('_or_', ' or ').replaceAll('_', ' ').replace(/^./, (letter) => letter.toUpperCase());
}
