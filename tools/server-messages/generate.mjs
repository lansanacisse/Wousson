// Le catalogue des refus du serveur, pour WhatsApp (ADR-056).
//
// L'application traduit les refus que PostgreSQL lève en français
// (`apps/app/lib/core/errors/server_messages.dart`). Le robot WhatsApp en a
// besoin aussi, pour répondre en anglais à qui écrit en anglais. Une Edge
// Function ne lit pas le code Flutter : ce script en tire un fichier TS.
//
//   node tools/server-messages/generate.mjs           écrit le fichier
//   node tools/server-messages/generate.mjs --check   échoue s'il diffère
//
// Le Dart reste la seule source : on ne modifie jamais le fichier généré.

import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const SOURCE = resolve(root, 'apps/app/lib/core/errors/server_messages.dart');
const TARGET = resolve(root, 'supabase/functions/_shared/server-messages.generated.ts');

/** Les paires (fr, en) de la liste `serverMessages`. */
export function parseCatalog(dart) {
  const start = dart.indexOf('const List<ServerMessage> serverMessages');
  const end = dart.indexOf('\n];', start);
  if (start < 0 || end < 0) throw new Error('liste serverMessages introuvable');
  const body = dart.slice(start, end);

  const pairs = [];
  let i = body.indexOf('[') + 1;
  while (true) {
    const open = body.indexOf('ServerMessage(', i);
    if (open < 0) break;
    i = open + 'ServerMessage('.length;
    const args = [''];
    let depth = 1;
    while (depth > 0) {
      const c = body[i];
      if (c === "'") {
        let s = '';
        i++;
        while (body[i] !== "'") {
          if (body[i] === '\\') {
            s += body[i + 1];
            i += 2;
          } else {
            s += body[i++];
          }
        }
        i++;
        args[args.length - 1] += s;
        continue;
      }
      if (c === '/' && body[i + 1] === '/') {
        i = body.indexOf('\n', i);
        continue;
      }
      if (c === '(') depth++;
      if (c === ')') depth--;
      if (c === ',' && depth === 1) args.push('');
      i++;
    }
    const [fr, en] = args.filter((a, k) => k < 2 || a !== '');
    if (fr === undefined || en === undefined || args.filter((a) => a !== '').length !== 2) {
      throw new Error(`ServerMessage mal lu près de « ${body.slice(open, open + 80)} »`);
    }
    pairs.push([fr, en]);
  }
  return pairs;
}

export function render(pairs) {
  const lines = pairs.map(([fr, en]) => `  [${JSON.stringify(fr)}, ${JSON.stringify(en)}],`);
  return [
    '// FICHIER GÉNÉRÉ par tools/server-messages/generate.mjs : ne pas modifier.',
    '// Source : apps/app/lib/core/errors/server_messages.dart.',
    '',
    '/** Les refus que le serveur rédige en français, et leur traduction anglaise. `%` : une valeur insérée. */',
    'export const SERVER_MESSAGES: readonly (readonly [string, string])[] = [',
    ...lines,
    '];',
    '',
  ].join('\n');
}

const expected = render(parseCatalog(readFileSync(SOURCE, 'utf8')));
if (process.argv.includes('--check')) {
  let actual = '';
  try {
    actual = readFileSync(TARGET, 'utf8');
  } catch {
    // absent : différent.
  }
  if (actual !== expected) {
    console.error('server-messages.generated.ts ne suit plus server_messages.dart : node tools/server-messages/generate.mjs');
    process.exit(1);
  }
  console.log('server-messages.generated.ts suit server_messages.dart');
} else {
  writeFileSync(TARGET, expected);
  console.log(`${TARGET} : ${expected.split('\n').length} lignes`);
}
