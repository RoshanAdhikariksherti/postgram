#!/usr/bin/env node
// Guards against Flutter's:
//   Container(color: ..., decoration: ...)  ->  "Cannot provide both a color and a decoration"
// The color argument is only shorthand for decoration: BoxDecoration(color: ...).
// Run: node tool/check_container_decoration.mjs
import fs from 'fs';
import path from 'path';

const files = [];
const walk = (dir) => {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full);
    else if (full.endsWith('.dart')) files.push(full);
  }
};
walk('lib');

const matchClose = (source, openIndex) => {
  const open = source[openIndex];
  const close = { '(': ')', '[': ']', '{': '}' }[open];
  let depth = 0;
  let inString = null;
  let inLineComment = false;
  for (let i = openIndex; i < source.length; i++) {
    const c = source[i];
    if (inLineComment) { if (c === '\n') inLineComment = false; continue; }
    if (inString) {
      if (c === '\\') { i++; continue; }
      if (c === inString) inString = null;
      continue;
    }
    if (c === '/' && source[i + 1] === '/') { inLineComment = true; i++; continue; }
    if (c === '\'' || c === '"') { inString = c; continue; }
    if (c === open) depth++;
    else if (c === close) { depth--; if (depth === 0) return i; }
  }
  return -1;
};

const violations = [];
for (const file of files) {
  const source = fs.readFileSync(file, 'utf8');
  let index = 0;
  while ((index = source.indexOf('Container(', index)) !== -1) {
    const openIndex = index + 'Container'.length;
    const closeIndex = matchClose(source, openIndex);
    if (closeIndex === -1) { index = openIndex + 1; continue; }
    const body = source.slice(openIndex + 1, closeIndex);
    let depth = 0;
    let inString = null;
    let hasColor = false;
    let hasDecoration = false;
    for (let i = 0; i < body.length; i++) {
      const c = body[i];
      if (inString) {
        if (c === '\\') { i++; continue; }
        if (c === inString) inString = null;
        continue;
      }
      if (c === '\'' || c === '"') { inString = c; continue; }
      if ('([{'.includes(c)) depth++;
      else if (')]}'.includes(c)) depth--;
      else if (depth === 0 && /[\s,(]/.test(body[i - 1] ?? ' ')) {
        if (body.startsWith('color:', i)) hasColor = true;
        if (body.startsWith('decoration:', i)) hasDecoration = true;
      }
    }
    if (hasColor && hasDecoration) {
      violations.push(`${file}:${source.slice(0, index).split('\n').length}`);
    }
    index = closeIndex;
  }
}

if (violations.length === 0) {
  console.log('OK: no Container mixes color: with decoration:');
  process.exit(0);
}
console.error('Container(color:, decoration:) conflicts found:');
for (const v of violations) console.error('  ' + v);
console.error('Move the color inside decoration: BoxDecoration(color: ..., ...).');
process.exit(1);
