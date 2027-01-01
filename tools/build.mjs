// Bundles the game into one self-contained HTML file, used by the web page and by the Android app.
import { build } from 'esbuild';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
const root = new URL('..', import.meta.url).pathname, rd = p => readFileSync(root + p, 'utf8');
const r = await build({ entryPoints: [root + 'src/main.js'], bundle: true, minify: true, format: 'iife', target: 'chrome80', write: false, legalComments: 'none' });
const font = `@font-face{font-family:'Jersey 15';src:url(data:font/woff2;base64,${readFileSync(root + 'node_modules/@fontsource/jersey-15/files/jersey-15-latin-400-normal.woff2').toString('base64')}) format('woff2')}`;
const html = rd('src/index.html').replace('/*CSS*/', () => font + rd('src/style.css')).replace('/*JS*/', () => r.outputFiles[0].text.replace(/<\/script/g, '<\\/script'));
mkdirSync(root + 'android/app/src/main/assets', { recursive: true }); mkdirSync(root + 'dist', { recursive: true });
for (const f of ['dist/index.html', 'android/app/src/main/assets/index.html']) writeFileSync(root + f, html);
console.log('built', (html.length / 1024).toFixed(0) + ' KB');
