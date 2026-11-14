import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {readPrototypeSources} from '../design/web/source-files.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const directory = path.join(root, 'design/spec');
const sheets = JSON.parse(fs.readFileSync(path.join(directory, 'styles.json'), 'utf8'));
const measurements = JSON.parse(fs.readFileSync(path.join(directory, 'measurements.json'), 'utf8'));
const {scripts, styles} = readPrototypeSources();
const lines = [
  '# 全量设计参数', '',
  '本文件由原稿浏览器样式表导出数据生成，按原来的规则顺序保留每项属性、条件、伪类、伪元素和重要性。实现说明见 [复刻规范](README.md)。', '',
  '同一选择器可以出现多次。必须结合条件、继承和后出现的规则确定最终值，不能只采用第一次匹配。CSS 自定义变量保留原始值；JavaScript 动态外观覆盖见复刻规范的玻璃材质公式。', '',
];
let count = 0;
const declared = new Set();
function render(rules, conditions = []) {
  for (const rule of rules) {
    if (rule.declarations) {
      count++;
      lines.push(`### ${String(count).padStart(4, '0')} ${rule.selector ?? rule.condition}`, '');
      if (conditions.length) lines.push(`条件：\`${conditions.join(' / ')}\`。`, '');
      lines.push('```css', `${rule.selector ?? rule.condition} {`);
      for (const {name, value, important} of rule.declarations) {
        declared.add(name);
        lines.push(`  ${name}: ${value}${important ? ' !important' : ''};`);
      }
      lines.push('}', '```', '');
    }
    if (rule.children) render(rule.children, [...conditions, rule.cssText.slice(0, rule.cssText.indexOf('{')).trim()]);
  }
}
for (const sheet of sheets) {
  lines.push(`## ${sheet.file}`, '');
  render(sheet.rules);
}
if (sheets.map(({file}) => file).join('\n') !== styles.map(({file}) => file).join('\n')) {
  throw new Error('Re-export styles.json from the current browser stylesheets before rebuilding the reference.');
}
for (const {file, source} of styles) {
  for (const [,variable] of source.matchAll(/(--[a-zA-Z0-9_-]+)\s*:/g)) {
    if (!declared.has(variable)) throw new Error(`Unexported design variable: ${variable} in ${file}`);
  }
}
lines.push('## 页面与弹层源码索引', '', '| 页面函数 | 原稿位置 |', '| --- | --- |');
for (const {file, source} of scripts) {
  for (const match of source.matchAll(/^function (render\w+)\(/gm)) {
    lines.push(`| \`${match[1]}\` | \`${file}:${source.slice(0, match.index).split('\n').length}\` |`);
  }
}
lines.push('', '### 弹层分支', '', '| 分支 | 原稿位置 |', '| --- | --- |');
const branches = new Set();
for (const {file, source} of scripts) {
  for (const match of source.matchAll(/sh\.type === '([^']+)'/g)) {
    if (branches.has(match[1])) continue;
    branches.add(match[1]);
    lines.push(`| \`${match[1]}\` | \`${file}:${source.slice(0, match.index).split('\n').length}\` |`);
  }
}
lines.push('', '## 实测场景索引', '', '| 场景 | 已记录元素数 |', '| --- | ---: |');
for (const [name, elements] of Object.entries(measurements.states)) {
  lines.push(`| \`${name}\` | ${elements.length} |`);
}
lines.push('', '实际边界框、字号、行高、颜色、间距等逐元素数据见 [measurements.json](measurements.json)。内容决定的高度只是对应场景的结果，不应改写成固定布局高度。', '');
fs.writeFileSync(path.join(directory, 'PARAMETERS.md'), lines.join('\n'));
console.log(`Documented ${count} declaration rules, ${branches.size} sheet branches and ${Object.keys(measurements.states).length} measured states.`);
