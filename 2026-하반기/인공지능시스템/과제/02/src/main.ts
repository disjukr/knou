import { writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { parseArgs } from 'node:util';
import { dataLoader, imageClassification, mnist } from '@blaten/datasets';
import { requestDevice } from '@blaten/typegpu/node';
import { typegpu } from '@blaten/typegpu';
import { compile, compileLazy, disposeTree, meanMetric, multiclassAccuracy, zeros, type TensorF32, type TensorTree } from '@blaten/core';
import * as baseline from './model.js';
import type { Images, Labels } from './model.js';
import * as batchNorm from './batchnorm.js';
import { renderReport } from './report.js';

const collate = imageClassification({ layout: 'Nchw', labels: 'oneHot' });
interface Prediction { index: number; expected: number; predicted: number }
interface Settings { epochs: number; batchSize: number; trainSize: number; testSize: number }
type Dataset = Awaited<ReturnType<typeof mnist>>;
type Train<State> = (state: State, x: Images, y: Labels) => { state: State; loss: TensorF32<[]>; scores: TensorF32<[number, 10]> };
interface Model<State> {
  initialize(): State;
  trainStep: Train<State>;
  predict(state: State, x: Images): TensorF32<[number, 10]>;
}

function count(value: string, key: string, max = Number.MAX_SAFE_INTEGER): number {
  const result = Number(value);
  if (!Number.isSafeInteger(result) || result < 1 || result > max) throw new Error(`Invalid --${key}: ${value}`);
  return result;
}

export async function main(root: string): Promise<void> {
  const { values } = parseArgs({ options: {
    help: { type: 'boolean' },
    epochs: { type: 'string', default: '5' },
    'batch-size': { type: 'string', default: '32' },
    'train-size': { type: 'string', default: '60000' },
    'test-size': { type: 'string', default: '10000' },
    'data-root': { type: 'string' },
    'batch-norm': { type: 'boolean' },
    compare: { type: 'boolean' },
  } });
  if (values.help) {
    console.log('node run.mjs [--batch-norm | --compare] [--epochs 5] [--batch-size 32] [--train-size 60000] [--test-size 10000] [--data-root PATH]');
    return;
  }
  const epochs = count(values.epochs, 'epochs');
  const batchSize = count(values['batch-size'], 'batch-size');
  const trainSize = count(values['train-size'], 'train-size', 60_000);
  const testSize = count(values['test-size'], 'test-size', 10_000);
  const dataRoot = values['data-root'] ? resolve(values['data-root']) : join(root, 'data', 'mnist');
  const [trainData, testData] = await Promise.all([
    mnist({ split: 'train', root: dataRoot }),
    mnist({ split: 'test', root: dataRoot }),
  ]);

  if (values.compare && values['batch-norm']) throw new Error('Choose --compare or --batch-norm');
  const settings: Settings = { epochs, batchSize, trainSize, testSize };
  if (values.compare) {
    const before = await run(root, baseline, 'baseline', trainData, testData, settings);
    const after = await run(root, batchNorm, 'batch-norm', trainData, testData, settings);
    const delta = 100 * (after.testAccuracy - before.testAccuracy);
    console.log(`BatchNorm test accuracy change: ${delta > 0 ? '+' : ''}${delta.toFixed(2)} percentage points`);
  } else if (values['batch-norm']) await run(root, batchNorm, 'batch-norm', trainData, testData, settings);
  else await run(root, baseline, 'baseline', trainData, testData, settings);
}

async function run<State extends TensorTree>(
  root: string, model: Model<State>, mode: 'baseline' | 'batch-norm', trainData: Dataset, testData: Dataset, settings: Settings,
) {
  const { epochs, batchSize, trainSize, testSize } = settings;
  using device = await requestDevice();
  let gpuError: string | undefined;
  device.addEventListener('uncapturederror', event => { gpuError ??= event.error.message });
  using backend = await typegpu({ device });
  let state = await backend.scope(() => backend.copyFrom(model.initialize()));
  const history: { epoch: number; loss: number; accuracy: number }[] = [];
  try {
    using demoX = zeros([batchSize, 1, 28, 28]);
    using training = compileLazy(model.trainStep, backend);
    using inference = await compile(model.predict, backend, { inputs: [state, demoX] });
    console.log(`ResBlk MNIST · ${mode} · ${trainSize} train / ${testSize} test · batch ${batchSize}`);
    for (let epoch = 1; epoch <= epochs; epoch++) {
      using lossMetric = meanMetric();
      using accuracy = multiclassAccuracy();
      const batches = dataLoader({ dataset: trainData, size: trainSize, batchSize, shuffleSeed: 137 + epoch, lastBatch: 'keep', collate });
      for await (const batch of batches) {
        using ownedBatch = batch;
        using x = batch.data.images.reshape([batch.size, 1, 28, 28]);
        const y = batch.data.targets;
        using executable = await training.prepare(state, x, y);
        const train = executable as unknown as Train<State>;
        const next = backend.scope(() => {
          const result = train(state, x, y);
          lossMetric.add(result.loss, { weight: batch.size });
          accuracy.add({ logits: result.scores, targets: y, validCount: batch.size });
          return result.state;
        });
        disposeTree(state);
        state = next;
      }
      const [loss, hitRate] = await backend.scope(() => Promise.all([lossMetric.compute().item(), accuracy.compute().item()]));
      if (gpuError) throw new Error(gpuError);
      history.push({ epoch, loss, accuracy: hitRate });
      console.log(`Epoch ${epoch}/${epochs} · loss ${loss.toFixed(4)} · accuracy ${(100 * hitRate).toFixed(2)}%`);
    }

    let correct = 0;
    const first: Prediction[] = [], errors: Prediction[] = [];
    for await (const batch of dataLoader({ dataset: testData, size: testSize, batchSize, lastBatch: 'pad', collate })) {
      using ownedBatch = batch;
      const predicted = await backend.scope(() => {
        const x = batch.data.images.reshape([batchSize, 1, 28, 28]);
        return inference(state, x).argmax(-1).read();
      });
      const labels = await batch.data.targets.read();
      for (let i = 0; i < batch.size; i++) {
        const expected = labels.indexOf(1, i * 10) - i * 10;
        const result = { index: batch.indices[i]!, expected, predicted: predicted[i]! };
        if (first.length < 25) first.push(result);
        if (expected === result.predicted) correct++;
        else if (errors.length < 25) errors.push(result);
      }
    }
    await backend.synchronize();
    if (gpuError) throw new Error(gpuError);
    const tiles = (rows: Prediction[]) => Promise.all(rows.map(async row => ({
      ...row, pixels: Array.from((await testData.get(row.index)).image.data),
    })));
    const basename = mode === 'batch-norm' ? 'results-bn' : 'results';
    const report = join(root, `${basename}.html`);
    await writeFile(report, renderReport(correct, testSize, await tiles(first), await tiles(errors), mode), 'utf8');
    const result = { mode, ...settings, history, correct, testAccuracy: correct / testSize };
    await writeFile(join(root, `${basename}.json`), JSON.stringify(result, null, 2) + '\n', 'utf8');
    console.log(`Test accuracy ${(100 * correct / testSize).toFixed(2)}% (${correct}/${testSize}) · ${report}`);
    return result;
  } finally {
    disposeTree(state);
  }
}
