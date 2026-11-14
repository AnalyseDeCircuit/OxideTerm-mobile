import { readFileSync } from 'node:fs';

// Tools follow the browser's order instead of maintaining a second manifest.
export function readPrototypeSources() {
  const html = readFileSync(new URL('index.html', import.meta.url), 'utf8');
  const read = (file) => ({
    file,
    source: readFileSync(new URL(file, import.meta.url), 'utf8'),
  });
  return {
    html,
    scripts: [...html.matchAll(/<script src="([^"]+)" defer><\/script>/g)]
      .map(([, file]) => read(file)),
    styles: [...html.matchAll(/<link rel="stylesheet" href="([^"]+)">/g)]
      .map(([, file]) => read(file)),
  };
}
