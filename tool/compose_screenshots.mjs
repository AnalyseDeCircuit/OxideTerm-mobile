import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

// Composes 3x/2x Flutter raw renders into README hero and showcase PNGs using
// headless Chrome. Outputs to docs/screenshots/.

const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const RAW_DIR = path.resolve('.local/screenshots/raw');
const OUT_DIR = path.resolve('docs/screenshots');

fs.mkdirSync(OUT_DIR, { recursive: true });

function dataUri(filename) {
  const bytes = fs.readFileSync(path.join(RAW_DIR, filename));
  return `data:image/png;base64,${bytes.toString('base64')}`;
}

const BASE_CSS = `
  * { box-sizing: border-box; margin: 0; padding: 0; }
  html, body {
    width: 100%;
    height: 100%;
    overflow: hidden;
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "SF Pro Text", sans-serif;
    background: #f3ede6;
    color: #18181b;
    -webkit-font-smoothing: antialiased;
  }
  .canvas {
    position: relative;
    width: 100%;
    height: 100%;
    overflow: hidden;
    display: flex;
    align-items: center;
    justify-content: center;
    background:
      radial-gradient(58% 68% at 16% 14%, rgba(251, 146, 60, 0.28) 0%, rgba(251, 146, 60, 0) 68%),
      radial-gradient(52% 64% at 86% 18%, rgba(147, 197, 253, 0.30) 0%, rgba(147, 197, 253, 0) 66%),
      radial-gradient(56% 62% at 52% 94%, rgba(234, 88, 12, 0.20) 0%, rgba(234, 88, 12, 0) 68%),
      radial-gradient(48% 52% at 84% 88%, rgba(196, 181, 253, 0.20) 0%, rgba(196, 181, 253, 0) 65%),
      linear-gradient(140deg, #faf5ef 0%, #f1e9e1 48%, #e6ebf2 100%);
  }
  .canvas::before {
    content: "";
    position: absolute;
    inset: 0;
    background-image:
      linear-gradient(rgba(24, 24, 27, 0.032) 1px, transparent 1px),
      linear-gradient(90deg, rgba(24, 24, 27, 0.032) 1px, transparent 1px);
    background-size: 44px 44px;
    mask-image: radial-gradient(82% 82% at 50% 50%, #000 30%, transparent 100%);
    pointer-events: none;
  }
  .canvas::after {
    content: "";
    position: absolute;
    inset: 0;
    border-radius: 0;
    box-shadow: inset 0 0 0 1px rgba(24, 24, 27, 0.06);
    pointer-events: none;
  }
  .phone {
    position: relative;
    border-radius: 44px;
    padding: 9px;
    background: linear-gradient(155deg, #3c404a 0%, #1b1d23 42%, #111318 75%, #2b2f38 100%);
    box-shadow:
      0 32px 64px -12px rgba(28, 25, 23, 0.34),
      0 14px 26px -8px rgba(28, 25, 23, 0.22),
      0 2px 6px rgba(28, 25, 23, 0.14),
      inset 0 1px 1.5px rgba(255, 255, 255, 0.32),
      inset 0 -1px 1px rgba(255, 255, 255, 0.08);
  }
  .phone-screen {
    position: relative;
    width: 100%;
    height: 100%;
    border-radius: 36px;
    overflow: hidden;
    background: #0b0c0e;
  }
  .phone-screen img {
    display: block;
    width: 100%;
    height: 100%;
    object-fit: cover;
  }
  .dynamic-island {
    position: absolute;
    top: 10px;
    left: 50%;
    transform: translateX(-50%);
    width: 72px;
    height: 20px;
    border-radius: 999px;
    background: #000;
    box-shadow: 0 0 0 1px rgba(255, 255, 255, 0.06);
    z-index: 3;
  }
  .home-indicator {
    position: absolute;
    bottom: 7px;
    left: 50%;
    transform: translateX(-50%);
    width: 96px;
    height: 4px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.28);
    z-index: 3;
  }
  .status-time {
    position: absolute;
    top: 12px;
    left: 22px;
    font-size: 10.5px;
    font-weight: 600;
    letter-spacing: 0.01em;
    color: rgba(255, 255, 255, 0.88);
    z-index: 3;
  }
  .status-icons {
    position: absolute;
    top: 14px;
    right: 20px;
    display: flex;
    align-items: center;
    gap: 5px;
    z-index: 3;
  }
  .battery {
    width: 17px;
    height: 9px;
    border-radius: 2.5px;
    border: 1px solid rgba(255, 255, 255, 0.55);
    padding: 1.5px;
    position: relative;
  }
  .battery::after {
    content: "";
    display: block;
    width: 100%;
    height: 100%;
    border-radius: 1px;
    background: rgba(255, 255, 255, 0.85);
  }
  .ipad {
    position: relative;
    border-radius: 28px;
    padding: 11px;
    background: linear-gradient(155deg, #3c404a 0%, #191b21 48%, #101216 80%, #2a2e37 100%);
    box-shadow:
      0 34px 70px -12px rgba(28, 25, 23, 0.36),
      0 14px 28px -8px rgba(28, 25, 23, 0.22),
      0 2px 6px rgba(28, 25, 23, 0.14),
      inset 0 1px 1.5px rgba(255, 255, 255, 0.30),
      inset 0 -1px 1px rgba(255, 255, 255, 0.08);
  }
  .ipad-screen {
    position: relative;
    width: 100%;
    height: 100%;
    border-radius: 18px;
    overflow: hidden;
    background: #0b0c0e;
  }
  .ipad-screen img {
    display: block;
    width: 100%;
    height: 100%;
    object-fit: cover;
  }
  .caption {
    margin-top: 15px;
    padding: 4px 12px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.56);
    border: 1px solid rgba(24, 24, 27, 0.08);
    backdrop-filter: blur(8px);
    text-align: center;
    font-size: 12.5px;
    font-weight: 600;
    letter-spacing: 0.01em;
    color: #27272a;
  }
`;

function phoneHtml(imgFile, { width, cls = '', style = '' }) {
  const height = Math.round((width - 18) * (852 / 393) + 18);
  return `
    <div class="phone ${cls}" style="width:${width}px;height:${height}px;${style}">
      <div class="phone-screen">
        <div class="status-time">9:41</div>
        <div class="dynamic-island"></div>
        <div class="status-icons"><div class="battery"></div></div>
        <img src="${dataUri(imgFile)}" />
        <div class="home-indicator"></div>
      </div>
    </div>
  `;
}

function renderHtmlToPng(html, outFile, width, height) {
  const tmpHtml = path.join(os.tmpdir(), `oxideterm-${path.basename(outFile)}.html`);
  fs.writeFileSync(tmpHtml, html, 'utf8');
  execFileSync(
    CHROME,
    [
      '--headless=new',
      '--disable-gpu',
      '--hide-scrollbars',
      '--force-device-scale-factor=2',
      `--window-size=${width},${height}`,
      `--screenshot=${path.join(OUT_DIR, outFile)}`,
      `file://${tmpHtml}`,
    ],
    { stdio: 'pipe' },
  );
  fs.unlinkSync(tmpHtml);
}

// 1. Hero: 3-iPhone staggered showcase (Hosts · Terminal · SFTP)
const heroHtml = `<!doctype html><html><head><meta charset="utf-8"><style>
  ${BASE_CSS}
  .stage {
    position: relative;
    z-index: 2;
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 28px;
  }
  .side {
    transform: translateY(18px) scale(0.93);
    opacity: 0.96;
  }
  .center {
    z-index: 3;
    transform: translateY(-6px);
    box-shadow:
      0 40px 80px -14px rgba(28, 25, 23, 0.42),
      0 18px 34px -10px rgba(28, 25, 23, 0.26),
      0 0 48px rgba(234, 88, 12, 0.14),
      inset 0 1px 1.5px rgba(255, 255, 255, 0.36);
  }
</style></head><body>
  <div class="canvas">
    <div class="stage">
      ${phoneHtml('phone_hosts.png', { width: 256, cls: 'side' })}
      ${phoneHtml('phone_terminal.png', { width: 274, cls: 'center' })}
      ${phoneHtml('phone_sftp.png', { width: 256, cls: 'side' })}
    </div>
  </div>
</body></html>`;

renderHtmlToPng(heroHtml, 'hero.png', 920, 620);

// 2. Editor, Tunnels & 33 Themes
const trioHtml = `<!doctype html><html><head><meta charset="utf-8"><style>
  ${BASE_CSS}
  .stage {
    position: relative;
    z-index: 2;
    display: flex;
    align-items: flex-start;
    justify-content: center;
    gap: 32px;
  }
  .col {
    display: flex;
    flex-direction: column;
    align-items: center;
  }
</style></head><body>
  <div class="canvas">
    <div class="stage">
      <div class="col">
        ${phoneHtml('phone_editor.png', { width: 252 })}
        <div class="caption">Remote Text Editor</div>
      </div>
      <div class="col">
        ${phoneHtml('phone_tunnels.png', { width: 252 })}
        <div class="caption">Port Forwarding (-L / -R / -D)</div>
      </div>
      <div class="col">
        ${phoneHtml('phone_themes.png', { width: 252 })}
        <div class="caption">33 OxideTerm Themes</div>
      </div>
    </div>
  </div>
</body></html>`;

renderHtmlToPng(trioHtml, 'editor-tunnels-themes.png', 920, 620);

// 3. iPad Adaptive Wide-Screen Layout (overlapping Hosts sidebar + Inline Terminal tabs)
const ipadHtml = `<!doctype html><html><head><meta charset="utf-8"><style>
  ${BASE_CSS}
  .ipad-stage {
    position: relative;
    z-index: 2;
    width: 860px;
    height: 540px;
  }
  .ipad-back {
    position: absolute;
    top: 12px;
    left: 16px;
    width: 620px;
    height: 432px;
    opacity: 0.94;
  }
  .ipad-front {
    position: absolute;
    bottom: 12px;
    right: 16px;
    width: 650px;
    height: 452px;
    z-index: 3;
    box-shadow:
      0 40px 82px -14px rgba(28, 25, 23, 0.42),
      0 18px 34px -10px rgba(28, 25, 23, 0.26),
      0 0 44px rgba(234, 88, 12, 0.12),
      inset 0 1px 1.5px rgba(255, 255, 255, 0.34);
  }
</style></head><body>
  <div class="canvas">
    <div class="ipad-stage">
      <div class="ipad ipad-back">
        <div class="ipad-screen">
          <img src="${dataUri('ipad_hosts.png')}" />
        </div>
      </div>
      <div class="ipad ipad-front">
        <div class="ipad-screen">
          <img src="${dataUri('ipad_terminal.png')}" />
        </div>
      </div>
    </div>
  </div>
</body></html>`;

renderHtmlToPng(ipadHtml, 'ipad-adaptive.png', 920, 580);

console.log('Composed showcase PNGs in docs/screenshots/');
