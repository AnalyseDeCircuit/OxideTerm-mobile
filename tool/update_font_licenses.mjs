import fs from 'node:fs/promises';

// Keep upstream license texts intact. Attribution and local changes are in NOTICE.txt.
const nerd = 'https://raw.githubusercontent.com/ryanoasis/nerd-fonts/v3.5.1';
const sources = {
  'NerdFonts.txt': `${nerd}/LICENSE`,
  'Codicons.txt': `${nerd}/src/glyphs/codicons/LICENSE.txt`,
  'FontAwesome.txt': `${nerd}/src/glyphs/font-awesome/LICENSE.txt`,
  'MaterialDesign.txt': `${nerd}/src/glyphs/materialdesign/LICENSE`,
  'Octicons.txt': `${nerd}/src/glyphs/octicons/LICENSE`,
  'Pomicons.txt': `${nerd}/src/glyphs/pomicons/LICENSE`,
  'PowerlineExtra.txt': `${nerd}/src/glyphs/powerline-extra/LICENSE`,
  'PowerlineSymbols.txt': `${nerd}/src/glyphs/powerline-symbols/LICENSE.txt`,
  'WeatherIcons.txt': `${nerd}/src/glyphs/weather-icons/OFL.txt`,
  'Devicon.txt': 'https://raw.githubusercontent.com/devicons/devicon/v2.17.0/LICENSE',
  'Devicons.txt': 'https://raw.githubusercontent.com/vorillaz/devicons/main/LICENSE',
  'Hack.txt': 'https://raw.githubusercontent.com/source-foundry/Hack/v3.003/LICENSE.md',
  'FontAwesomeExtension.txt': 'https://raw.githubusercontent.com/AndreLZGava/font-awesome-extension/master/LICENCE',
  'FontLogos.txt': 'https://raw.githubusercontent.com/Lukas-W/font-logos/v1.3.0/LICENSE',
  'SetiUI.txt': 'https://raw.githubusercontent.com/jesseweed/seti-ui/v0.8.1/LICENSE.md',
  'IECPowerSymbols.txt': 'https://raw.githubusercontent.com/jloughry/Unicode/master/LICENSE.txt',
};

const directory = new URL('../assets/licenses/nerd-fonts/', import.meta.url);
await fs.mkdir(directory, {recursive: true});
for (const [file, source] of Object.entries(sources)) {
  const response = await fetch(source);
  if (!response.ok) throw new Error(`${file}: HTTP ${response.status}`);
  await fs.writeFile(new URL(file, directory), await response.text());
  console.log(`Saved ${file}`);
}
