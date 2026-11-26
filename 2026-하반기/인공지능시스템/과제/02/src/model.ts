import { crossEntropy, tensor, valueAndGrad, zeros, type Shape, type TensorF32 } from '@blaten/core';

export type Images = TensorF32<[number, 1, 28, 28]>;
export type Labels = TensorF32<[number, 10]>;
export type Feature = TensorF32<[number, number, number, number]>;
export type Layer<W extends Shape, B extends Shape> = { weight: TensorF32<W>; bias: TensorF32<B> };
export type Conv = Layer<[number, number, number, number], [1, number, 1, 1]>;
type Dense<I extends number, O extends number> = Layer<[I, O], [O]>;
export type Block = { first: Conv; second: Conv };
export type Parameters = {
  stem: Conv;
  block1: Block;
  block2: Block;
  tail: Conv;
  hidden: Dense<512, 64>;
  classifier: Dense<64, 10>;
};
export type State = { parameters: Parameters; velocity: Parameters };

export function initialize(): State {
  let seed = 137;
  const random = () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 4294967296;
  };
  const layers = (momentum: boolean): Parameters => {
    function weight<const S extends Shape>(shape: S, fanIn: number, fanOut: number): TensorF32<S> {
      if (momentum) return zeros(shape);
      const limit = Math.sqrt(6 / (fanIn + fanOut));
      return tensor(Float32Array.from({ length: shape.reduce((a, b) => a * b, 1) }, () => (2 * random() - 1) * limit), { shape });
    }
    const conv = (inputs: number, outputs: number): Conv => ({
      weight: weight([outputs, inputs, 3, 3], 9 * inputs, 9 * outputs), bias: zeros([1, outputs, 1, 1]),
    });
    const block = (): Block => ({ first: conv(64, 64), second: conv(64, 64) });
    return {
      stem: conv(1, 64), block1: block(), block2: block(), tail: conv(64, 32),
      hidden: { weight: weight([512, 64], 512, 64), bias: zeros([64]) },
      classifier: { weight: weight([64, 10], 64, 10), bias: zeros([10]) },
    };
  };
  return { parameters: layers(false), velocity: layers(true) };
}

const topLeft = tensor([1, 0, 0, 0], { shape: [1, 1, 2, 2] });
const topRight = tensor([0, 1, 0, 0], { shape: [1, 1, 2, 2] });
const bottomLeft = tensor([0, 0, 1, 0], { shape: [1, 1, 2, 2] });
const bottomRight = tensor([0, 0, 0, 1], { shape: [1, 1, 2, 2] });

function maximum(a: Feature, b: Feature): Feature {
  'use kernel';
  return a.add(b.sub(a).relu());
}

export function maxPool2x2(x: Feature, outH: number, outW: number): Feature {
  'use kernel';
  const folded = x.reshape([x.shape[0] * x.shape[1], 1, x.shape[2], x.shape[3]]);
  const a = folded.conv2d(topLeft, { stride: 2 });
  const b = folded.conv2d(topRight, { stride: 2 });
  const c = folded.conv2d(bottomLeft, { stride: 2 });
  const d = folded.conv2d(bottomRight, { stride: 2 });
  return maximum(maximum(a, b), maximum(c, d)).reshape([x.shape[0], x.shape[1], outH, outW]);
}

function residual(x: Feature, p: Block): Feature {
  'use kernel';
  const hidden = x.conv2d(p.first.weight, { padding: 1 }).add(p.first.bias).relu();
  return hidden.conv2d(p.second.weight, { padding: 1 }).add(p.second.bias).add(x).relu();
}

function logits(p: Parameters, x: Images) {
  'use kernel';
  const stem = x.conv2d(p.stem.weight).add(p.stem.bias).relu();
  const first = maxPool2x2(residual(stem, p.block1), 13, 13);
  const second = maxPool2x2(residual(first, p.block2), 6, 6);
  return classify(second.conv2d(p.tail.weight).add(p.tail.bias), p);
}

export function classify(features: Feature, p: Parameters) {
  'use kernel';
  const tail = features.reshape([features.shape[0], 512]);
  const hidden = tail.matmul(p.hidden.weight).add(p.hidden.bias).relu();
  return hidden.matmul(p.classifier.weight).add(p.classifier.bias);
}

export function predict(state: State, x: Images) {
  'use kernel';
  return logits(state.parameters, x).softmax();
}

function trainingLoss(p: Parameters, x: Images, y: Labels) {
  'use kernel';
  const scores = logits(p, x);
  return [crossEntropy(scores, y), scores] as const;
}

const differentiated = valueAndGrad(trainingLoss, { hasAux: true });

function updateTensor<S extends Shape>(p: TensorF32<S>, v: TensorF32<S>, g: TensorF32<S>) {
  'use kernel';
  // The three operands have identical shapes, so neither update changes the shape.
  const velocity = v.mul(0.9).sub(g.mul(0.01)) as unknown as TensorF32<S>;
  return { parameter: p.add(velocity) as unknown as TensorF32<S>, velocity };
}

export function update<W extends Shape, B extends Shape>(p: Layer<W, B>, v: Layer<W, B>, g: Layer<W, B>) {
  'use kernel';
  const weight = updateTensor(p.weight, v.weight, g.weight);
  const bias = updateTensor(p.bias, v.bias, g.bias);
  return {
    parameters: { weight: weight.parameter, bias: bias.parameter },
    velocity: { weight: weight.velocity, bias: bias.velocity },
  };
}

export function updateModel(p: Parameters, v: Parameters, g: Parameters): State {
  'use kernel';
  const s = update(p.stem, v.stem, g.stem);
  const b1a = update(p.block1.first, v.block1.first, g.block1.first);
  const b1b = update(p.block1.second, v.block1.second, g.block1.second);
  const b2a = update(p.block2.first, v.block2.first, g.block2.first);
  const b2b = update(p.block2.second, v.block2.second, g.block2.second);
  const t = update(p.tail, v.tail, g.tail);
  const h = update(p.hidden, v.hidden, g.hidden);
  const c = update(p.classifier, v.classifier, g.classifier);
  return {
    parameters: {
      stem: s.parameters, block1: { first: b1a.parameters, second: b1b.parameters },
      block2: { first: b2a.parameters, second: b2b.parameters }, tail: t.parameters, hidden: h.parameters, classifier: c.parameters,
    },
    velocity: {
      stem: s.velocity, block1: { first: b1a.velocity, second: b1b.velocity },
      block2: { first: b2a.velocity, second: b2b.velocity }, tail: t.velocity, hidden: h.velocity, classifier: c.velocity,
    },
  };
}

export function trainStep(state: State, x: Images, y: Labels) {
  'use kernel';
  const result = differentiated(state.parameters, x, y);
  return { loss: result.value, scores: result.aux, state: updateModel(state.parameters, state.velocity, result.grads) };
}
