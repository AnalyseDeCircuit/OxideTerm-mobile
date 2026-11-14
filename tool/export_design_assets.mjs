import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const source = fs.readFileSync(path.join(root, 'design/web/js/catalog.js'), 'utf8');
const css = fs.readFileSync(path.join(root, 'design/web/tokens.css'), 'utf8');

// Convert the approved OKLCH tokens to the sRGB colors used by Flutter.
function color(value) {
  const match = /^oklch\(([\d.]+)% ([\d.]+) ([\d.]+)(?: \/ ([\d.]+))?\)$/.exec(value);
  if (!match) throw new Error(`Unsupported color: ${value}`);
  const l = Number(match[1]) / 100;
  const c = Number(match[2]);
  const h = Number(match[3]) * Math.PI / 180;
  const a = c * Math.cos(h), b = c * Math.sin(h);
  const L = (l + .3963377774 * a + .2158037573 * b) ** 3;
  const M = (l - .1055613458 * a - .0638541728 * b) ** 3;
  const S = (l - .0894841775 * a - 1.291485548 * b) ** 3;
  const rgb = [4.0767416621*L-3.3077115913*M+.2309699292*S,
    -1.2684380046*L+2.6097574011*M-.3413193965*S,
    -.0041960863*L-.7034186147*M+1.707614701*S];
  const bytes = [Math.round(Number(match[4] ?? 1) * 255), ...rgb.map(v => {
    const srgb = v <= .0031308 ? 12.92*v : 1.055*v**(1/2.4)-.055;
    return Math.round(Math.min(1, Math.max(0, srgb))*255);
  })];
  return `0x${bytes.map(v=>v.toString(16).padStart(2,'0')).join('')}`;
}

const names = ['ui-bg','ui-surface','ui-surface-2','ui-ink','ui-ink-secondary',
  'ui-ink-tertiary','ui-hairline','accent','ok','lg-border','lg-pill-on',
  'term-bg','term-fg','term-red','term-green','term-yellow','term-blue','term-magenta','term-cyan',
  'ui-inset-well','switch-off','control-knob','control-knob-border',
  'cta-bg','cta-ink','danger','danger-soft','danger-ink','warn','accent-soft','accent-rim',
  'term-muted','lg-key','lg-key-hover','scrim-bg'];
const themes = [...source.matchAll(/\{ id: '([^']+)', lineage: '([^']+)', mode: '(dark|light)', en: '([^']+)'/g)].map(([,id,lineage,mode,name])=>{
  const block = css.match(new RegExp(`body\\[data-theme="${id}"\\] \\{([^}]+)\\}`))?.[1];
  if (!block) throw new Error(`Missing theme ${id}`);
  const colors = Object.fromEntries(names.map(token=>{
    const value=block.match(new RegExp(`--${token}: ([^;]+);`))?.[1]
      ?? css.match(new RegExp(`--${token}: ([^;]+);`))?.[1];
    if(!value)throw new Error(`Missing ${token} in ${id}`);
    return [token, color(value)];
  }));
  colors['lg-shadow'] = color(block.match(/--lg-shadow: [^;]*?(oklch\([^;]+\));/)?.[1]);
  return {id,name,lineage,mode,colors};
});
if(themes.length!==33)throw new Error(`Expected 33 design themes, found ${themes.length}`);
fs.mkdirSync(path.join(root,'assets/design'),{recursive:true});
fs.writeFileSync(path.join(root,'assets/design/themes.json'),JSON.stringify(themes,null,2)+'\n');

const icons=source.match(/const ICONS = \{([\s\S]+?)\n\};/)?.[1];
fs.mkdirSync(path.join(root,'assets/icons'),{recursive:true});
for(const [,name,data] of icons.matchAll(/(\w+): '([^']+)'/g)){
  fs.writeFileSync(path.join(root,`assets/icons/${name}.svg`),`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="${data}" fill="none" stroke="black" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg>\n`);
}
console.log(`Exported ${themes.length} themes and original design icons.`);
