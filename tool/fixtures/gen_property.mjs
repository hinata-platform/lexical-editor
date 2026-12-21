#!/usr/bin/env node
/**
 * gen_property.mjs — a property corpus for the wire contract.
 *
 * The hand-picked corpus in gen_fixtures.mjs mostly holds default values, and
 * a property the port drops compares equal to its default — the bug is
 * invisible exactly where it would matter. This generator draws each node's
 * properties from the serialization schema the node declares upstream
 * (`@lexical/fast-check`), so most values are not the default.
 *
 * For every sample it wraps the node in the smallest valid document, lets real
 * Lexical canonicalize it, and records two encodings of the same document:
 *
 *   full     editorState.toJSON()      — the legacy form every version reads
 *   compact  editorState.toJSON(true)  — Lexical 0.51+'s opt-in compact form,
 *                                        which omits defaults and derived fields
 *
 * A sample is kept only if upstream itself treats it as canonical: `full` is a
 * fixed point and `compact` parses back to `full`. The port must then decode
 * both to `full`.
 *
 * Numbers are mapped into the domain real documents use (small non-negative
 * integers for bitmasks and counts, finite positive sizes): fast-check draws
 * any double, and `detail: -1.6e149` tells nothing about a real document.
 *
 * Usage:
 *   node gen_property.mjs --generate <file.jsonl.gz> [--runs 300]
 *   node gen_property.mjs --check <file.jsonl.gz> [--runs 300]
 *
 * The seed is fixed, so --check regenerates and compares byte for byte.
 */

import {readFileSync, writeFileSync} from 'node:fs';
import {gunzipSync, gzipSync} from 'node:zlib';

import {nodeArbitrary} from '@lexical/fast-check';
import {CodeHighlightNode, CodeNode} from '@lexical/code';
import {HorizontalRuleNode} from '@lexical/extension';
import {HashtagNode} from '@lexical/hashtag';
import {createHeadlessEditor} from '@lexical/headless';
import {AutoLinkNode, LinkNode} from '@lexical/link';
import {ListItemNode, ListNode} from '@lexical/list';
import {MarkNode} from '@lexical/mark';
import {HeadingNode, QuoteNode} from '@lexical/rich-text';
import {TableCellNode, TableNode, TableRowNode} from '@lexical/table';
import * as fc from 'fast-check';
import {LineBreakNode, ParagraphNode, RootNode, TabNode, TextNode} from 'lexical';

const SEED = 20261221;

const nodes = [
  HeadingNode, QuoteNode, ListNode, ListItemNode, LinkNode, AutoLinkNode,
  CodeNode, CodeHighlightNode, TableNode, TableRowNode, TableCellNode,
  MarkNode, HashtagNode, HorizontalRuleNode,
];

const T = (text = 'x') => ({type: 'text', text});
const P = (children = [T()]) => ({type: 'paragraph', children});
const doc = (children, root = {}) => ({root: {...root, type: 'root', children}});
const cell = (p = {}) => ({...p, type: 'tablecell', children: [P()]});
const row = (p = {}, cells = [cell()]) => ({...p, type: 'tablerow', children: cells});

// Node class → the smallest valid document holding one node with `p`.
const cases = {
  root: [RootNode, (p) => doc([P()], p)],
  paragraph: [ParagraphNode, (p) => doc([{...p, type: 'paragraph', children: [T()]}])],
  text: [TextNode, (p) => doc([P([{...p, type: 'text', text: p.text ?? 'x'}])])],
  tab: [TabNode, (p) => doc([P([T('a'), {...p, type: 'tab'}, T('b')])])],
  linebreak: [LineBreakNode, (p) => doc([P([T('a'), {...p, type: 'linebreak'}, T('b')])])],
  heading: [HeadingNode, (p) => doc([{...p, type: 'heading', children: [T()]}])],
  quote: [QuoteNode, (p) => doc([{...p, type: 'quote', children: [T()]}])],
  code: [CodeNode, (p) => doc([{...p, type: 'code', children: [T('let a')]}])],
  'code-highlight': [
    CodeHighlightNode,
    (p) => doc([{type: 'code', children: [{...p, type: 'code-highlight', text: p.text ?? 'x'}]}]),
  ],
  list: [ListNode, (p) => doc([{...p, type: 'list', children: [{type: 'listitem', children: [T()]}]}])],
  listitem: [
    ListItemNode,
    (p) => doc([{type: 'list', listType: 'check', children: [{...p, type: 'listitem', children: [T()]}]}]),
  ],
  link: [LinkNode, (p) => doc([P([{...p, type: 'link', children: [T()]}])])],
  autolink: [AutoLinkNode, (p) => doc([P([{...p, type: 'autolink', children: [T()]}])])],
  mark: [MarkNode, (p) => doc([P([{...p, type: 'mark', children: [T()]}])])],
  hashtag: [HashtagNode, (p) => doc([P([{...p, type: 'hashtag', text: p.text ?? '#x'}])])],
  table: [TableNode, (p) => doc([{...p, type: 'table', children: [row()]}])],
  tablerow: [TableRowNode, (p) => doc([{type: 'table', children: [row(p)]}])],
  tablecell: [TableCellNode, (p) => doc([{type: 'table', children: [row({}, [cell(p)])]}])],
  horizontalrule: [HorizontalRuleNode, (p) => doc([P(), {...p, type: 'horizontalrule'}, P()])],
};

const INT = {detail: 4, format: 2048, textFormat: 2048, indent: 8, headerState: 4, frozenColumnCount: 4, frozenRowCount: 4};
const ONE = {colSpan: 4, rowSpan: 4, start: 100, value: 100};
function realistic(key, v) {
  const a = Math.abs(v);
  const n = Number.isFinite(a) ? Math.trunc(a % 1e6) : 7;
  if (key in INT) return n % INT[key];
  if (key in ONE) return 1 + (n % ONE[key]);
  return 20 + (n % 480) + Math.round((a % 1) * 100) / 100;
}
function sanitize(v, key) {
  if (typeof v === 'number') return realistic(key, v);
  if (Array.isArray(v)) return v.map((x) => sanitize(x, key));
  if (v && typeof v === 'object') {
    return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, sanitize(x, k)]));
  }
  return v;
}

function sorted(v) {
  if (Array.isArray(v)) return v.map(sorted);
  if (v && typeof v === 'object') {
    return Object.fromEntries(
      Object.keys(v).filter((k) => v[k] !== undefined).sort().map((k) => [k, sorted(v[k])]),
    );
  }
  return v;
}
const same = (a, b) => JSON.stringify(sorted(a)) === JSON.stringify(sorted(b));
const editor = () => createHeadlessEditor({nodes, onError: (e) => { throw e; }});

async function build(runs) {
  const lines = [];
  const stats = {};
  for (const [name, [klass, wrap]] of Object.entries(cases)) {
    const s = (stats[name] = {kept: 0, notCanonical: 0, duplicate: 0});
    const seen = new Set();
    for (const raw of await fc.sample(nodeArbitrary(klass), {numRuns: runs, seed: SEED})) {
      let full, compact;
      try {
        const e = editor();
        e.setEditorState(e.parseEditorState(JSON.stringify(wrap(sanitize(raw)))));
        full = sorted(e.getEditorState().toJSON());
        compact = sorted(e.getEditorState().toJSON(true));
        const again = editor();
        again.setEditorState(again.parseEditorState(JSON.stringify(full)));
        const fromCompact = again.parseEditorState(JSON.stringify(compact)).toJSON();
        if (!same(again.getEditorState().toJSON(), full) || !same(fromCompact, full)) {
          s.notCanonical++;
          continue;
        }
      } catch {
        s.notCanonical++;
        continue;
      }
      const line = JSON.stringify({name, full, compact});
      if (seen.has(line)) {
        s.duplicate++;
        continue;
      }
      seen.add(line);
      s.kept++;
      lines.push(line);
    }
  }
  return {text: lines.join('\n') + '\n', stats, count: lines.length};
}

async function main() {
  const argv = process.argv.slice(2);
  const flag = (n) => (argv.indexOf(n) === -1 ? undefined : argv[argv.indexOf(n) + 1]);
  const runs = Number(flag('--runs') ?? 300);
  const gen = flag('--generate');
  const check = flag('--check');
  if (!gen && !check) {
    console.log('usage: gen_property.mjs --generate|--check <file.jsonl.gz> [--runs 300]');
    return 1;
  }
  const {text, stats, count} = await build(runs);
  console.table(stats);
  if (gen) {
    writeFileSync(gen, gzipSync(Buffer.from(text), {level: 9, mtime: 0}));
    console.log(`${count} documents written to ${gen}`);
    return 0;
  }
  const existing = gunzipSync(readFileSync(check)).toString();
  if (existing === text) {
    console.log(`${count} documents, unchanged`);
    return 0;
  }
  console.log('property corpus differs from what the installed Lexical produces');
  return 2;
}

main().then((code) => process.exit(code), (err) => { console.error(err); process.exit(2); });
