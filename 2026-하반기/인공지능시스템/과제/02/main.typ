#set page(
  paper: "a4",
  margin: (top: 20mm, bottom: 12mm, left: 12mm, right: 12mm),
  numbering: "1",
  number-align: center,
)
#set text(font: ("Noto Serif KR", "Libertinus Serif"), size: 10pt, lang: "ko")
#set par(justify: true, leading: 0.65em)
#show raw.where(block: true): set text(font: "D2Coding")
#show raw.where(block: true): set block(breakable: false)
#show math.equation.where(block: true): set align(left)
#show math.equation.where(block: true): it => block(inset: (left: 1.3cm), it)

#let item(title, body) = [
  #if title != none { block(sticky: true, below: 15pt)[*#title*] }
  #block(
    width: 100%,
    breakable: true,
    stroke: 0.6pt + gray,
    inset: (top: 24pt, bottom: 24pt, left: 12pt, right: 12pt),
  )[#body]
]
#let subsection(title) = block(above: 14pt, below: 10pt, sticky: true)[*#title*]
#let refone = link("https://proceedings.mlr.press/v37/ioffe15.html")[\[1\]]
#let reftwo = link("https://proceedings.neurips.cc/paper_files/paper/2018/hash/905056c1ac1dad141560467e0a99e1cf-Abstract.html")[\[2\]]

#align(center)[*\[프라임칼리지\] 인공지능시스템 - 2차 과제물*]
#v(14pt)
#align(right)[*이름:* 최종찬]
#v(18pt)

#let code(source) = raw(source, lang: "javascript", block: true)

#item("1. 배치 정규화에 대하여 설명하라. (50점)", [
  #subsection("배치 정규화란?")

  배치 정규화(Batch Normalization, BN)는 신경망의 중간 활성값에서 현재 미니배치의 평균을 빼고, 표준편차에 해당하는 크기로 나눈 다음, 학습 가능한 계수로 다시 크기와 위치를 조절하는 연산이다.

  예를 들어 합성곱 층의 출력이 BN을 거쳐 ReLU로 전달된다.\
  앞쪽 가중치가 갱신되면서 합성곱 출력의 크기도 달라지므로, BN은 순전파할 때마다 그 배치의 출력으로 통계를 새로 계산한다.

  입력 이미지의 픽셀을 255로 나누는 전처리는 데이터에 한 번 적용되고, BN은 학습 중 신경망 내부에서 실행된다. #refone


  아래 코드는 한 채널에서 모은 활성값을 #raw("xs") 배열로 받아 통계를 구하고 정규화한다.

  #code("const EPS = 1e-5;\nconst mean = xs => xs.reduce((sum, x) => sum + x, 0) / xs.length;\n\nfunction batchStats(xs) {\n  const m = mean(xs);\n  const variance = mean(xs.map(x => (x - m) ** 2));\n  return { mean: m, variance };\n}\n\nfunction normalize(xs, stats, gamma = 1, beta = 0) {\n  const sd = Math.sqrt(stats.variance + EPS);\n  return xs.map(x => ((x - stats.mean) / sd) * gamma + beta);\n}")

  #raw("batchStats")는 값을 평균에서 얼마나 떨어졌는지 구하고, 그 거리의 제곱을 평균 내어 분산을 계산한다.\
  #raw("normalize")는 평균을 뺀 값을 #raw("sd")로 나눈다. 분산이 0이어도 분모가 0이 되지 않도록 작은 양수 #raw("EPS")를 더한다.\
  이때 표준화한 값의 평균은 0이고, 분산은 원래 분산이 #raw("EPS")보다 충분히 클 때 1에 가깝다.\
  #raw("gamma")와 #raw("beta")는 기본값 1과 0에서 시작해 기울기로 갱신한다. 예를 들어 #raw("gamma")를 2로 하면 값의 퍼짐이 두 배가 되고, #raw("beta")를 1로 하면 출력 평균이 1로 옮겨간다. ReLU 앞에서 #raw("beta")를 조절하면 0을 넘는 활성값의 비율도 바뀔 수 있다.
  한 입력이 통계 계산에 참여하기 때문에 역전파에서도 배치 안의 샘플들이 서로의 기울기에 영향을 줄 수 있다.

  \

  #subsection("왜 배치 정규화가 필요한가")

  한 채널에서 통계를 낼 값이 네 개라고 하자.\
  앞쪽 층의 가중치를 갱신한 뒤 네 값이 모두 4만큼 커지면, 값 사이의 간격은 그대로지만 0보다 큰 값만 통과시키는 ReLU의 결과는 달라진다.

  #code("const relu = xs => xs.map(x => Math.max(0, x));\nconst original = [-3, -1, 1, 3];\nconst shifted = original.map(x => x + 4);\nconsole.log(relu(original), relu(shifted)); // [0, 0, 1, 3] [1, 3, 5, 7]\n\nconst bnRelu = xs => relu(normalize(xs, batchStats(xs)));\nconsole.log(bnRelu(original), bnRelu(shifted)); // 두 배열의 결과가 같다")

  ReLU를 통과하는 값이 2개에서 4개가 되면 뒤쪽 층이 받는 신호도 달라진다. 두 배열의 평균은 각각 0과 4다. 각 평균을 빼면 둘 다 #raw("[-3, -1, 1, 3]")이 되고 분산도 같다. 위 마지막 줄에서는 같은 #raw("gamma"), #raw("beta")가 적용되므로 BN을 거친 ReLU 결과도 같다. 이렇게 BN은 앞단 출력의 기준점 변화가 뒤쪽 층에 전달되는 영향을 줄인다. #refone

  이 예제는 출력이 같은 폭으로 움직이는 경우다.\
  BN의 후속 연구에서는 BN을 적용하면 가중치가 조금 변해도 기울기의 변화가 더 예측 가능한 경우를 관찰했다. #reftwo
])

#pagebreak()

#item(none, [
  #subsection("배치 정규화는 어떻게 하는가")

  이미지 두 장을 합성곱에 넣었다고 하자. 같은 필터가 첫 번째 이미지에서 #raw("[2, 4]"), 두 번째 이미지에서 #raw("[6, 8]")을 만들었다면, 네 값을 함께 모아 평균 5와 분산 5를 구한다. 다른 필터가 만든 값은 따로 계산한다. 이렇게 같은 필터가 각 이미지에서 만든 값들이 한 채널에 모인다.

  실습의 합성곱 출력은 \[배치, 채널, 높이, 너비\] 순서로 저장된다. 같은 필터끼리 묶으려면 채널 축은 남겨 두고 이미지와 위치에 해당하는 0·2·3번 축으로 평균을 낸다. #refone

  #code("// raw.shape: [배치, 채널, 높이, 너비]\nconst avg = raw.mean([0, 2, 3], true);\nconst centered = raw.sub(avg);\nconst variance = centered.mul(centered).mean([0, 2, 3], true);")

  #raw("true")는 평균을 낸 축을 길이 1로 남기는 옵션이다. 이미지 두 장에 필터 한 개, 높이 1, 너비 2인 예시에서는 #box[#raw("[2, 1, 1, 2]")]가 #box[#raw("[1, 1, 1, 1]")]이 된다. #raw("raw.sub(avg)")는 이 평균 5를 네 값 각각에서 뺀다.

  \

  학습할 때는 이번 배치의 평균 5와 분산 5로 정규화한다. 추론 때도 평균을 다시 내면, 같은 이미지의 예측이 같이 넣은 이미지에 따라 달라질 수 있다. 그래서 학습하면서 배치마다 평균과 분산을 조금씩 #raw("running")에 모아 두고, 추론에서는 그 값을 고정해서 쓴다.

  #code("function trainBN(xs, running, gamma, beta) {\n  const batch = batchStats(xs);\n  return {\n    output: normalize(xs, batch, gamma, beta),\n    running: {\n      mean: 0.9 * running.mean + 0.1 * batch.mean,\n      variance: 0.9 * running.variance + 0.1 * batch.variance,\n    },\n  };\n}\n\nfunction inferBN(xs, running, gamma, beta) {\n  return normalize(xs, running, gamma, beta);\n}")

  누적값은 평균 0, 분산 1에서 시작한다. 첫 배치의 평균과 분산이 각각 5이므로, 이전 값의 90%와 이번 값의 10%를 합치면 누적 평균은 0.5, 누적 분산은 1.4가 된다. 다음 배치가 들어오면 이 두 값이 새 출발점이 된다.

  #code("const step = trainBN([2, 4, 6, 8], { mean: 0, variance: 1 }, 1, 0);\nconsole.log(step.running); // { mean: 0.5, variance: 1.4 }\n\nconst [alone] = inferBN([6], step.running, 1, 0);\nconst [together] = inferBN([6, 20], step.running, 1, 0);\nconsole.log(alone === together); // true")

  마지막 줄의 #raw("true")는 같은 활성값 6을 혼자 넣었을 때와 값 20을 같이 넣었을 때 정규화 결과가 같다는 뜻이다. 둘 다 같은 누적 평균과 분산을 읽기 때문이다. 실제 모델은 채널마다 이 누적 통계를 저장하고, 추론할 때 학습한 #raw("gamma"), #raw("beta")와 함께 사용한다. #refone


  잔차 블록에서는 BN을 어느 경로에 두는지도 중요하다. 실습에서는 주 경로를 #raw("Conv → BN → ReLU → Conv → BN") 순서로 계산하고, 마지막 BN의 출력에 원래 입력을 더한 뒤 ReLU를 적용했다. 이렇게 하면 지름길에서 전달되는 값은 유지하면서 주 경로의 보정 값에만 채널별 정규화를 적용할 수 있다.

  배치가 작거나 비슷한 샘플이 한 배치에 몰리면 평균과 분산이 전체 데이터를 잘 대표하지 못할 수 있다. CNN은 공간 위치를 함께 집계하지만 이웃 값은 서로 비슷할 수 있다. BN에는 통계를 계산하는 연산도 더해지므로, 학습 시간은 손실과 별도로 측정해야 한다.
])

#subsection("")
#refone Ioffe, S. & Szegedy, C. (2015). _Batch Normalization: Accelerating Deep Network Training by Reducing Internal Covariate Shift_. ICML, 448-456.\
#reftwo Santurkar, S. 외 (2018). _How Does Batch Normalization Help Optimization?_ NeurIPS 31.

#pagebreak()
#show raw.where(block: true): set text(size: 9pt)

#let before = json("results.json")
#let after = json("results-bn.json")
#for key in ("epochs", "batchSize", "trainSize", "testSize") {
  assert(before.at(key) == after.at(key), message: "The experiment settings must match.")
}
#let decimal(x, places) = str(calc.round(x, digits: places))
#let percent(x) = decimal(100 * x, 2) + "%"
#let signed(x, places) = (if x > 0 { "+" } else { "" }) + decimal(x, places)
#let grouped(x) = {
  let high = calc.floor(x / 1000)
  let rest = str(x - high * 1000)
  if high == 0 { rest } else { str(high) + "," + "0" * (3 - rest.len()) + rest }
}
#let bn-source = read("src/batchnorm.ts")
#let bn-excerpt = "  const raw =" + bn-source.split("  const raw =").at(1).split("\n    },").first() + "\n    },\n  };"
#let rules = 0.45pt + luma(180)
#let head = luma(245)

#item("2. 12강의 CNN MNIST 실습 프로그램을 배치 정규화를 적용하여 수정하고, 실행 결과를 비교하라. (50점)", [
  #subsection("원 실습과 수정한 모델")

  12강 실습 노트북 #raw("ResBlk_MNIST.ipynb")의 잔차 CNN을 TypeScript와 blaten·TypeGPU로 옮겼다. MNIST의 $28 times 28$ 회색조 이미지를 0에서 1 사이의 값으로 바꾸고, NCHW 텐서를 모델에 넣었다. 기준 모델은 원 실습의 합성곱, 잔차 연결, 최대 풀링과 완전연결층 구성을 유지했다. 실험 모델에는 합성곱 여섯 개 뒤에 채널별 BN을 추가했다. 합성곱 결과에 활성화가 바로 이어지는 곳에서는 ReLU 앞에, 각 잔차 블록의 두 번째 합성곱에서는 지름길과 더하기 전에 BN을 적용했다. 마지막 32채널 합성곱의 출력은 BN을 거쳐 펼쳤다.

  #table(
    columns: (1.13fr, 2.12fr, 0.92fr), align: (left, left, left),
    inset: (x: 6pt, y: 4pt), stroke: rules,
    fill: (_, y) => if y == 0 { head },
    table.header([*단계*], [*BatchNorm 적용 흐름*], [*출력 형태*]),
    [첫 합성곱], [Conv 64 → BN → ReLU], [$64 times 26 times 26$],
    [잔차 블록 1 / 풀링], [잔차 블록 → $2 times 2$ 최대 풀링], [$64 times 13 times 13$],
    [잔차 블록 2 / 풀링], [잔차 블록 → $2 times 2$ 최대 풀링], [$64 times 6 times 6$],
    [마지막 합성곱], [Conv 32 → BN], [$32 times 4 times 4$],
    [분류기], [Flatten → Dense 64 → ReLU → Dense 10 → Softmax], [클래스 10개],
  )

  잔차 블록의 주 경로는 #raw("Conv → BN → ReLU → Conv → BN")이고, 그 결과와 블록 입력을 더한 뒤 ReLU를 적용했다. 첫 합성곱과 마지막 합성곱에는 패딩을 적용하지 않았다. 잔차 블록 안의 합성곱은 패딩 1로 공간 크기를 유지했다. BN의 스케일·이동값을 각각 1·0에서 시작했고, 누적 평균·분산은 0·1에서 시작했다.

  \

  #subsection("BatchNorm 구현")

  #raw("src/batchnorm.ts")에서 합성곱 출력 #raw("raw")의 0·2·3번 축으로 평균과 분산을 계산한다. #raw("normalize")는 $epsilon = 10^(-5)$를 분산에 더한 뒤 역제곱근을 구하고, 채널별 스케일과 이동값을 적용한다. 다음은 학습 경로의 실제 코드 일부다.

  #raw(bn-excerpt, lang: "typescript", block: true)

  추론 경로는 평균과 분산을 새로 계산하지 않고, 학습 스텝에서 반환한 누적 통계를 사용한다. 학습에는 원 실습과 같은 학습률 0.01, 모멘텀 0.9의 SGD를 사용했다. MNIST 정수 라벨은 one-hot 벡터로 바꾸고, 학습 시에는 logits에서 교차 엔트로피를 계산했다. 예측 시에는 Softmax 출력에서 가장 큰 클래스의 번호를 읽었다.

  \

  #subsection("비교 조건")

  두 모델을 같은 CNN 초기 가중치와 같은 셔플 순서로 각각 처음부터 학습했다. 학습 세트의 처음 #grouped(before.trainSize)장과 별도 테스트 세트의 처음 #grouped(before.testSize)장을 사용했다. 배치 크기는 #before.batchSize, 학습 횟수는 #before.epochs epoch이고, 한 epoch당 128번씩 가중치를 갱신했다. 과제 폴더에서 #raw("npm ci")를 실행한 뒤 다음 명령으로 두 실험을 재현할 수 있다.

  #raw("node run.mjs --compare --epochs 2 --batch-size 8 --train-size 1024 --test-size 2048", lang: "powershell", block: true)
])

#pagebreak()

#item(none, [
  #subsection("정량 비교")

  학습 손실은 한 epoch에서 처리한 샘플들의 평균 교차 엔트로피다. 학습 정확도는 같은 epoch의 미니배치에서 가중치 갱신 전에 얻은 예측을 집계했다. 테스트 정확도는 두 번째 epoch가 끝난 뒤 모델 가중치를 고정하고, 별도의 테스트 이미지에서 정답을 맞힌 비율로 계산했다.

  #table(
    columns: (1.1fr, 1fr, 1fr, 1fr), align: (left, right, right, right),
    inset: (x: 7pt, y: 6pt), stroke: rules,
    fill: (_, y) => if y == 0 { head },
    table.header([*지표*], [*BN 미적용*], [*BN 적용*], [*변화*]),
    [1 epoch 학습 손실], decimal(before.history.at(0).loss, 4), decimal(after.history.at(0).loss, 4), signed(after.history.at(0).loss - before.history.at(0).loss, 4),
    [1 epoch 학습 정확도], percent(before.history.at(0).accuracy), percent(after.history.at(0).accuracy), signed(100 * (after.history.at(0).accuracy - before.history.at(0).accuracy), 2) + "%p",
    [2 epoch 학습 손실], decimal(before.history.at(1).loss, 4), decimal(after.history.at(1).loss, 4), signed(after.history.at(1).loss - before.history.at(1).loss, 4),
    [2 epoch 학습 정확도], percent(before.history.at(1).accuracy), percent(after.history.at(1).accuracy), signed(100 * (after.history.at(1).accuracy - before.history.at(1).accuracy), 2) + "%p",
    [*테스트 정확도*], [*#percent(before.testAccuracy)*], [*#percent(after.testAccuracy)*], [*#signed(100 * (after.testAccuracy - before.testAccuracy), 2)%p*],
    [테스트 정답 수], [#grouped(before.correct) / #grouped(before.testSize)], [#grouped(after.correct) / #grouped(after.testSize)], [#signed(after.correct - before.correct, 0)장],
  )

  첫 epoch에서 BN 모델의 손실은 #decimal(after.history.at(0).loss, 4)였고, 기준 모델은 #decimal(before.history.at(0).loss, 4)였다. 둘째 epoch에서도 BN 모델의 손실이 더 낮았다. 테스트 정확도는 *#percent(before.testAccuracy)에서 #percent(after.testAccuracy)로 #decimal(100 * (after.testAccuracy - before.testAccuracy), 2)%p 증가*했다. 오분류는 #grouped(before.testSize - before.correct)장에서 #grouped(after.testSize - after.correct)장으로 줄었다. 순증한 정답 수는 BN을 적용하면서 맞히게 된 사례 수와 틀리게 된 사례 수의 차이다.

  \

  #subsection("같은 이미지의 예측 사례")

  테스트의 처음 25장 중 기준 모델이 틀렸고 BN 모델이 맞힌 세 사례를 비교했다. 번호는 0부터 센 테스트 인덱스다. 아래 그림과 예측값은 두 실행 리포트에서 같은 이미지의 기록을 대조해 뽑았다.

  #figure(
    [
      #align(center)[#image("mnist-samples.png", width: 94mm, alt: "테스트 인덱스 1, 7, 13의 MNIST 숫자 2, 9, 0")]
      #v(2pt)
      #align(center)[
        #block(width: 101.5mm)[
          #grid(
            columns: (1fr, 1fr, 1fr), align: center,
            [번호 1 · 정답 2\ 예측 6 → 2],
            [번호 7 · 정답 9\ 예측 4 → 9],
            [번호 13 · 정답 0\ 예측 9 → 0],
          )
        ]
      ]
    ],
    caption: [기준 모델의 예측에서 BatchNorm 모델의 예측으로 바뀐 사례],
  )

  \

  #subsection("해석과 실험 범위")

  같은 초기화와 갱신 횟수에서 더 낮은 학습 손실을 얻었고, 별도 테스트 세트에서도 더 많은 이미지를 맞혔다. 이 비교는 선택한 부분집합과 한 초기화에서 두 epoch 동안 관찰한 결과다. 전체 MNIST에서 더 오래 학습하거나 초기화와 배치 크기를 바꾸었을 때에도 5.81%p 차이가 유지되는지는 추가 실험으로 확인할 수 있다.

  실행 기록은 #raw("results.json"), #raw("results-bn.json"), #raw("results.html"), #raw("results-bn.html")에 있다.
])
