interface Tile { index: number; expected: number; predicted: number; pixels: number[] }

export function renderReport(correct: number, total: number, first: Tile[], errors: Tile[], mode: 'baseline' | 'batch-norm'): string {
  return `<!doctype html>
<html lang="ko">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>ResBlk MNIST</title>
<style>
  body { max-width: 660px; margin: 2rem auto; padding: 0 1rem; font: 1rem system-ui; color: #202a36; }
  section { display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)); gap: 1rem; }
  figure { margin: 0; text-align: center; }
  canvas { display: block; width: 100%; image-rendering: pixelated; border: 1px solid #dde2e7; }
  figcaption { padding-top: .3rem; }
</style>
<h1>ResBlk MNIST</h1>
<p>배치 정규화 ${mode === 'batch-norm' ? '사용' : '미사용'}</p>
<p>테스트 정확도 ${(100 * correct / total).toFixed(2)}% (${correct}/${total})</p>
<h2>처음 ${first.length}개 이미지의 예측</h2>
<section id="predictions"></section>
<h2>처음 ${errors.length}개 오인식 (정답 → 예측)</h2>
<section id="errors"></section>
<script>
function draw(grid, rows, showExpected) {
  for (const row of rows) {
    const figure = document.createElement('figure');
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 28;
    canvas.setAttribute('aria-label', 'MNIST #' + row.index);
    const context = canvas.getContext('2d');
    const image = context.createImageData(28, 28);
    row.pixels.forEach((byte, i) => {
      const shade = 255 - byte;
      image.data.set([shade, shade, shade, 255], i * 4);
    });
    context.putImageData(image, 0, 0);
    const caption = document.createElement('figcaption');
    caption.textContent = showExpected ? row.expected + ' → ' + row.predicted : row.predicted;
    figure.append(canvas, caption);
    grid.append(figure);
  }
}
draw(document.querySelector('#predictions'), ${JSON.stringify(first)}, false);
draw(document.querySelector('#errors'), ${JSON.stringify(errors)}, true);
</script>
</html>`;
}
