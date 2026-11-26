# ResBlk MNIST

`ResBlk_MNIST.ipynb`의 모델과 학습 흐름을 blaten과 TypeGPU로 옮긴 실험이다.
Node.js 22.12 이상과 WebGPU를 지원하는 환경에서 실행한다. npm에 공개된 @blaten 패키지를 사용한다.

```powershell
npm ci
node run.mjs --epochs 2 --batch-size 8 --train-size 1024 --test-size 256
```

옵션 없이 실행하면 노트북과 같이 MNIST 학습 이미지 60,000장과 테스트 이미지
10,000장, 배치 크기 32, 5 epoch를 사용한다. 첫 실행에서 이 폴더의 `data/mnist`에 데이터를 받는다. 다른 IDX 캐시를 사용하려면 `--data-root`를 지정한다.

- 구조는 `Conv64 → Residual64 → MaxPool → Residual64 → MaxPool → Conv32 → Flatten → Dense64 → Dense10 → Softmax`다.
- SGD 학습률은 0.01, momentum은 0.9다. 손실은 one-hot 라벨과 logits로 계산하는 cross-entropy다.
- TypeGPU에서는 NCHW를 사용하며, Dense에 들어가는 Flatten 순서도 NCHW를 따른다. 2×2 max pooling은 기존 stride-2 convolution과 원소별 최댓값으로 구성한다.
- `results.html`에 테스트 정확도, 처음 25개 예측, 처음 25개 오인식의 정답과 예측을 저장한다.

## BatchNorm 비교

```powershell
node run.mjs --compare --epochs 2 --batch-size 8 --train-size 1024 --test-size 2048
```

`--compare`는 같은 초기 가중치, 데이터 순서, 배치 크기, momentum SGD로
두 모델을 각각 처음부터 학습한다. BatchNorm은 합성곱 6개 뒤에 붙였고,
학습에는 채널별 배치 통계, 추론에는 학습 중 누적한 평균과 분산을 사용한다.
BatchNorm 모델만 실행하려면 `--batch-norm`을 사용한다.

기본 모델의 결과는 `results.html`과 `results.json`, BatchNorm 모델의 결과는
`results-bn.html`과 `results-bn.json`에 저장한다.
