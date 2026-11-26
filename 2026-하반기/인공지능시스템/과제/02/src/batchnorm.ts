import { crossEntropy, ones, valueAndGrad, zeros, type TensorF32 } from '@blaten/core';
import { classify, initialize as initializeBase, maxPool2x2, update, updateModel } from './model.js';
import type { Block, Conv, Feature, Images, Labels, Layer, Parameters, State as Base } from './model.js';

type ChannelShape = [1, number, 1, 1];
type Channel = TensorF32<ChannelShape>;
type Affine = Layer<ChannelShape, ChannelShape>;
type Stats = { mean: Channel; variance: Channel };
type Pair<T> = { first: T; second: T };
type Layers<T> = { stem: T; block1: Pair<T>; block2: Pair<T>; tail: T };
type Trainable = { base: Parameters; affine: Layers<Affine> };
type State = { base: Base; affine: Layers<Affine>; velocity: Layers<Affine>; running: Layers<Stats> };

function layers<T>(make: (channels: number) => T): Layers<T> {
  return {
    stem: make(64), block1: { first: make(64), second: make(64) },
    block2: { first: make(64), second: make(64) }, tail: make(32),
  };
}

export function initialize(): State {
  return {
    base: initializeBase(),
    affine: layers(c => ({ weight: ones([1, c, 1, 1]), bias: zeros([1, c, 1, 1]) })),
    velocity: layers(c => ({ weight: zeros([1, c, 1, 1]), bias: zeros([1, c, 1, 1]) })),
    running: layers(c => ({ mean: zeros([1, c, 1, 1]), variance: ones([1, c, 1, 1]) })),
  };
}

function normalize(centered: Feature, variance: Channel, affine: Affine): Feature {
  'use kernel';
  return centered.mul(variance.add(0.00001).rsqrt().mul(affine.weight)).add(affine.bias);
}

function trainConv(x: Feature, p: Conv, affine: Affine, running: Stats, padding: number) {
  'use kernel';
  const raw = x.conv2d(p.weight, { padding }).add(p.bias);
  const mean = raw.mean([0, 2, 3], true);
  const centered = raw.sub(mean);
  const variance = centered.mul(centered).mean([0, 2, 3], true);
  return {
    features: normalize(centered, variance, affine),
    running: {
      mean: running.mean.mul(0.9).add(mean.mul(0.1)),
      variance: running.variance.mul(0.9).add(variance.mul(0.1)),
    },
  };
}

function inferConv(x: Feature, p: Conv, affine: Affine, running: Stats, padding: number): Feature {
  'use kernel';
  return normalize(x.conv2d(p.weight, { padding }).add(p.bias).sub(running.mean), running.variance, affine);
}

function trainBlock(x: Feature, p: Block, affine: Pair<Affine>, running: Pair<Stats>) {
  'use kernel';
  const a = trainConv(x, p.first, affine.first, running.first, 1);
  const b = trainConv(a.features.relu(), p.second, affine.second, running.second, 1);
  return { features: b.features.add(x).relu(), running: { first: a.running, second: b.running } };
}

function inferBlock(x: Feature, p: Block, affine: Pair<Affine>, running: Pair<Stats>): Feature {
  'use kernel';
  const a = inferConv(x, p.first, affine.first, running.first, 1).relu();
  return inferConv(a, p.second, affine.second, running.second, 1).add(x).relu();
}

function trainingLoss(p: Trainable, running: Layers<Stats>, x: Images, y: Labels) {
  'use kernel';
  const stem = trainConv(x, p.base.stem, p.affine.stem, running.stem, 0);
  const b1 = trainBlock(stem.features.relu(), p.base.block1, p.affine.block1, running.block1);
  const b2 = trainBlock(maxPool2x2(b1.features, 13, 13), p.base.block2, p.affine.block2, running.block2);
  const tail = trainConv(maxPool2x2(b2.features, 6, 6), p.base.tail, p.affine.tail, running.tail, 0);
  const scores = classify(tail.features, p.base);
  return [crossEntropy(scores, y), {
    scores, running: { stem: stem.running, block1: b1.running, block2: b2.running, tail: tail.running },
  }] as const;
}

const differentiated = valueAndGrad(trainingLoss, { hasAux: true });

export function predict(state: State, x: Images) {
  'use kernel';
  const p = state.base.parameters;
  const a = state.affine;
  const r = state.running;
  const stem = inferConv(x, p.stem, a.stem, r.stem, 0).relu();
  const b1 = inferBlock(stem, p.block1, a.block1, r.block1);
  const b2 = inferBlock(maxPool2x2(b1, 13, 13), p.block2, a.block2, r.block2);
  const tail = inferConv(maxPool2x2(b2, 6, 6), p.tail, a.tail, r.tail, 0);
  return classify(tail, p).softmax();
}

export function trainStep(state: State, x: Images, y: Labels) {
  'use kernel';
  const p = state.affine;
  const v = state.velocity;
  const result = differentiated({ base: state.base.parameters, affine: p }, state.running, x, y);
  const g = result.grads.affine;
  const s = update(p.stem, v.stem, g.stem);
  const a = update(p.block1.first, v.block1.first, g.block1.first);
  const b = update(p.block1.second, v.block1.second, g.block1.second);
  const c = update(p.block2.first, v.block2.first, g.block2.first);
  const d = update(p.block2.second, v.block2.second, g.block2.second);
  const t = update(p.tail, v.tail, g.tail);
  const next: State = {
    base: updateModel(state.base.parameters, state.base.velocity, result.grads.base),
    affine: { stem: s.parameters, block1: { first: a.parameters, second: b.parameters }, block2: { first: c.parameters, second: d.parameters }, tail: t.parameters },
    velocity: { stem: s.velocity, block1: { first: a.velocity, second: b.velocity }, block2: { first: c.velocity, second: d.velocity }, tail: t.velocity },
    running: result.aux.running,
  };
  return { loss: result.value, scores: result.aux.scores, state: next };
}
