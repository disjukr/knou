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

  배치 정규화(Batch Normalization, BN)는 한 배치의 활성값에서 평균을 빼고 표준편차로 나누는 방법이다. 표준화한 값의 크기와 평균은 모델이 학습한 두 값으로 조절한다. #refone

  한 채널에서 모은 값을 #raw("xs")에 담았다면 다음처럼 계산한다.

  #code("const EPS = 1e-5;\nconst mean = xs => xs.reduce((sum, x) => sum + x, 0) / xs.length;\n\nfunction batchStats(xs) {\n  const m = mean(xs);\n  const variance = mean(xs.map(x => (x - m) ** 2));\n  return { mean: m, variance };\n}\n\nfunction normalize(xs, stats, gamma = 1, beta = 0) {\n  const sd = Math.sqrt(stats.variance + EPS);\n  return xs.map(x => ((x - stats.mean) / sd) * gamma + beta);\n}")

  분산이 0일 때도 나눗셈을 할 수 있게 제곱근을 구하기 전에 분산에 #raw("1e-5")를 더한다. 표준화한 값의 평균은 0이고, 원래 분산이 #raw("1e-5")보다 충분히 크면 새 분산은 1에 가깝다.

  모델은 표준화한 값에 #raw("gamma")를 곱하고 #raw("beta")를 더한다. 예를 들어 #raw("gamma")가 2면 값이 평균에서 두 배로 멀어지고, #raw("beta")가 1이면 출력 평균이 1이 된다. 두 값은 모델이 학습한다.

  \

  #subsection("왜 배치 정규화가 필요한가")

  앞쪽 층의 가중치가 바뀌어 한 채널의 모든 값이 4씩 커졌다고 하자. 값 사이의 간격은 그대로다. 하지만 ReLU는 0보다 큰 값만 통과시키므로 출력에 남는 값이 두 개에서 네 개로 늘어난다.

  #code("const relu = xs => xs.map(x => Math.max(0, x));\nconst original = [-3, -1, 1, 3];\nconst shifted = original.map(x => x + 4);\nconsole.log(relu(original), relu(shifted)); // [0, 0, 1, 3] [1, 3, 5, 7]\n\nconst bnRelu = xs => relu(normalize(xs, batchStats(xs)));\nconsole.log(bnRelu(original), bnRelu(shifted)); // 두 배열의 결과가 같다")

  두 배열에서 각자의 평균을 빼면 모두 #raw("[-3, -1, 1, 3]")이 된다. 분산도 같아서 BN을 거친 ReLU의 결과가 같다. 앞쪽 층의 값이 통째로 커졌을 때 그 변화가 뒤쪽 층까지 이어지는 것을 줄일 수 있다. #refone

  BN의 후속 연구에서는 BN을 쓰면 가중치를 조금 바꿨을 때 손실의 기울기도 덜 급하게 변해, 가중치를 어느 방향으로 조정할지 판단하기 쉬워진다고 보고했다. #reftwo
])

#pagebreak()

#item(none, [
  #subsection("배치 정규화는 어떻게 하는가")

  같은 필터가 첫 이미지에서 #raw("[2, 4]"), 둘째 이미지에서 #raw("[6, 8]")을 만들었다고 하자. 네 값을 모으면 평균과 분산이 모두 5다. 필터 하나가 만든 값들이 한 채널을 이루며, 이 계산은 채널마다 따로 한다.

  아래 코드에서는 채널별로 배치에 든 이미지의 값을 모아 평균과 분산을 구한다. #raw("[0, 2, 3]")은 값을 모으는 축인 배치, 높이, 너비를 가리킨다. #refone

  #code("// raw.shape: [배치, 채널, 높이, 너비]\nconst avg = raw.mean([0, 2, 3], true);\nconst centered = raw.sub(avg);\nconst variance = centered.mul(centered).mean([0, 2, 3], true);")

  채널마다 구한 평균을 원래 값에서 뺄 수 있게, #raw("true")로 평균을 낸 축의 길이를 1로 남긴다.

  \

  학습할 때는 이번 배치의 통계로 정규화한다. 추론에서는 학습 중에 모아 둔 통계를 쓴다. 그래야 어떤 이미지를 함께 넣든 같은 이미지에 같은 정규화가 적용된다.

  #code("function trainBN(xs, running, gamma, beta) {\n  const batch = batchStats(xs);\n  return {\n    output: normalize(xs, batch, gamma, beta),\n    running: {\n      mean: 0.9 * running.mean + 0.1 * batch.mean,\n      variance: 0.9 * running.variance + 0.1 * batch.variance,\n    },\n  };\n}\n\nfunction inferBN(xs, running, gamma, beta) {\n  return normalize(xs, running, gamma, beta);\n}")

  누적 평균과 분산은 0과 1에서 시작한다. 첫 배치의 평균과 분산은 모두 5다. 이번 배치를 정규화할 때는 이 값들을 바로 쓰고, 누적값은 각각 0.5와 1.4로 갱신한다.

  #code("const step = trainBN([2, 4, 6, 8], { mean: 0, variance: 1 }, 1, 0);\nconsole.log(step.running); // { mean: 0.5, variance: 1.4 }\n\nconst [alone] = inferBN([6], step.running, 1, 0);\nconst [together] = inferBN([6, 20], step.running, 1, 0);\nconsole.log(alone === together); // true")

  값 6을 혼자 넣든 20과 함께 넣든 결과는 같다. 두 경우 모두 같은 누적 평균과 분산을 쓰기 때문이다. #refone

  배치가 너무 작거나 비슷한 이미지로만 채워지면 평균과 분산이 전체 데이터를 잘 대표하지 못할 수 있다.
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

#item("2. 12강의 CNN을 이용한 MNIST 필기 숫자 인식 실습 프로그램을 배치 정규화를 적용하여 수정하고, 실행 결과를 비교해 보라. (50점)", [
  (12강의 TensorFlow 실습 노트북을 TypeScript와 #link("https://github.com/disjukr/blaten")[blaten]으로 옮겨 구현했습니다.)

  #subsection("모델 구조")

  같은 구조의 잔차 CNN 두 개를 준비하고, 한 모델에만 합성곱 층마다 BN을 넣었다.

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

  잔차 블록에서는 #raw("Conv → BN → ReLU → Conv → BN")의 결과에 블록의 입력을 더하고 ReLU를 적용한다.\
  블록 안에서는 패딩 1로 높이와 너비를 유지했다.

  \

  #subsection("BatchNorm 구현")

  #raw(bn-excerpt, lang: "typescript", block: true)

  #raw("gamma")와 #raw("beta")는 각각 1과 0으로, 누적 평균과 분산은 0과 1로 시작했다.

  \

  #subsection("비교 조건")

  MNIST 픽셀값을 255로 나눠 입력했다. 두 모델의 합성곱과 분류기는 같은 가중치에서 시작했고, 학습 이미지도 같은 순서로 넣었다. 학습 이미지 #grouped(before.trainSize)장을 #(before.batchSize)장씩 묶어 전체를 #(before.epochs)번 학습한 뒤, 별도 이미지 #grouped(before.testSize)장으로 평가했다.\
  두 모델 모두 교차 엔트로피 손실을 썼고, 학습률 0.01과 모멘텀 0.9의 SGD로 가중치를 갱신했다.
])

#pagebreak()

#item(none, [
  #subsection("학습과 테스트 결과")

  배치마다 가중치를 갱신하기 전에 학습 손실과 정확도를 기록했다.

  #table(
    columns: (1.1fr, 1fr, 1fr, 1fr), align: (left, right, right, right),
    inset: (x: 7pt, y: 6pt), stroke: rules,
    fill: (_, y) => if y == 0 { head },
    table.header([*지표*], [*BN 미적용*], [*BN 적용*], [*변화*]),
    [1회차 학습 손실], decimal(before.history.at(0).loss, 4), decimal(after.history.at(0).loss, 4), signed(after.history.at(0).loss - before.history.at(0).loss, 4),
    [1회차 학습 정확도], percent(before.history.at(0).accuracy), percent(after.history.at(0).accuracy), signed(100 * (after.history.at(0).accuracy - before.history.at(0).accuracy), 2) + "%p",
    [2회차 학습 손실], decimal(before.history.at(1).loss, 4), decimal(after.history.at(1).loss, 4), signed(after.history.at(1).loss - before.history.at(1).loss, 4),
    [2회차 학습 정확도], percent(before.history.at(1).accuracy), percent(after.history.at(1).accuracy), signed(100 * (after.history.at(1).accuracy - before.history.at(1).accuracy), 2) + "%p",
    [*테스트 정확도*], [*#percent(before.testAccuracy)*], [*#percent(after.testAccuracy)*], [*#signed(100 * (after.testAccuracy - before.testAccuracy), 2)%p*],
    [테스트 정답 수], [#grouped(before.correct) / #grouped(before.testSize)], [#grouped(after.correct) / #grouped(after.testSize)], [#signed(after.correct - before.correct, 0)장],
  )

  BN을 넣은 모델은 두 회차 모두 학습 손실이 더 낮았고, 테스트 정확도는 *#decimal(100 * (after.testAccuracy - before.testAccuracy), 2)%p* 높았다.

  \

  #subsection("같은 이미지의 예측 사례")

  BN을 넣은 모델만 맞힌 이미지를 몇 장 가져와 봤다.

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
    caption: [배치 정규화 적용 전후 예측],
  )

  \

  #subsection("실험 범위")

  이번 비교에서는 배치 크기와 학습 데이터를 고정했다. 배치 크기를 바꾸거나 다른 데이터로 학습하면 정확도 차이도 달라질 수 있다.
])
