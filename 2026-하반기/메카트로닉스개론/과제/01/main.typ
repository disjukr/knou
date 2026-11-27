#set page(
  paper: "a4",
  margin: (top: 20mm, bottom: 12mm, left: 12mm, right: 12mm),
  numbering: "1",
  number-align: center,
)
#set text(font: ("Noto Serif KR", "Libertinus Serif"), size: 11pt, lang: "ko")
#set par(justify: true, leading: 0.65em)
#show link: underline

#let ruby-plus-sales = "https://eu.robotshop.com/products/robosense-ruby-plus-128-beam-lidar-for-l4-autonomous-vehicles"
#let ot128-sales = "https://sensorpartners.com/en/product/hesai-ot128/"
#let better(body) = table.cell(fill: rgb("#d5f2dc"), body)
#let section-title(body) = block(sticky: true, text(size: 16pt, weight: "bold", body))

#align(center)[
  #text(size: 20pt, weight: "bold")[\[프라임칼리지\] 메카트로닉스개론 - 수업과제]
]
#v(14pt)
#align(right)[*이름:* 최종찬]
#v(18pt)

#section-title[문제 1. 센서]

#h(1em)메카트로닉스 시스템에서 사용할 수 있는 센서 중 하나를 자유롭게 선택하고 이 센서가 작동하는 원리를 조사하여 서술하시오. 그리고 선택된 센서와 관련해서 실제 시판되고 있는 제품 2개를 선정해서 이의 성능을 센서의 주요 성능 지표 기준에서 비교하시오.
#v(12pt)

#section-title[3D 라이다]
#block(
  width: 100%,
  stroke: 0.6pt + gray,
  inset: (top: 24pt, bottom: 24pt, left: 12pt, right: 12pt),
)[
  *작동 원리*

  라이다는 레이저 빛을 짧게 쏘고, 물체에 맞아 돌아오는 데 걸린 시간을 잰다. 이 시간에 빛의 속도를 곱하면 빛이 오간 거리가 나온다. 그 절반이 센서에서 물체까지의 거리다. 이를 비행시간(ToF) 방식이라고 한다.

  센서가 한 바퀴 돌면서 위아래 여러 방향의 거리를 재면, 물체 표면의 위치를 3차원 공간에 점으로 찍을 수 있다. 이렇게 모은 점을 점군이라고 한다.

  #v(8pt)
  *사용 분야*

  - *자율주행차* — 주변 차량과 보행자 감지
  - *물류 로봇* — 창고 지도 작성과 장애물 회피
  - *측량* — 건물과 지형의 3차원 기록

  #v(8pt)
  *시판 제품 비교*

  #table(
    columns: (0.85fr, 1fr, 1fr),
    inset: 7pt,
    stroke: 0.5pt + gray,
    table.header(
      [*성능 지표*],
      [*#link(ruby-plus-sales)[로보센스 Ruby Plus]*],
      [*#link(ot128-sales)[헤사이 OT128]*],
    ),
    [스캔 방식], [회전식 3D], [회전식 3D],
    [채널 수], [128], [128],
    [검출 거리 (반사율 10%)], better[*240 m* (장거리 채널)], [200 m (장거리 채널)],
    [시야각 (수평 × 수직)], [360° × 40°], [360° × 40°],
    [초당 점 수 (단일 반사)], better[*약 461만 점* (고성능 모드) \ 약 230만 점 (균형 모드)], [약 346만 점],
  )
]
