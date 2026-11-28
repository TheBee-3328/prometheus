#!/usr/bin/env node
'use strict';
/**
 * PROMETHEUS Discord webhook notifier (embeds).
 * Usage: see DISCORD_FORMAT.md
 *
 *   discord_notify.js <kind> [--title T] [--desc D] [--field "Name|Value|inline"]...
 *   discord_notify.js --raw-json '{"embeds":[...]}'
 */
const fs = require('fs');
const path = require('path');
const https = require('https');
const http = require('http');

const DIR = __dirname;
const WEBHOOK_FILE = path.join(DIR, 'discord_webhook.url');

const COLORS = {
  online: 0x3498db,
  keep: 0x2ecc71,
  reject: 0xe67e22,
  throw: 0xf1c40f,
  enwik8: 0x1abc9c,
  enwik9: 0x9b59b6,
  progress: 0x95a5a6,
};

function die(msg) {
  console.error(msg);
  process.exit(1);
}

function readWebhook() {
  if (!fs.existsSync(WEBHOOK_FILE)) die(`missing webhook file: ${WEBHOOK_FILE}`);
  const url = fs.readFileSync(WEBHOOK_FILE, 'utf8').trim();
  if (!url.startsWith('http')) die('webhook file does not look like a URL');
  return url;
}

function parseArgs(argv) {
  const out = { kind: null, title: null, desc: null, fields: [], raw: null };
  let i = 0;
  if (argv[0] === '--raw-json') {
    out.raw = argv[1];
    return out;
  }
  out.kind = argv[0];
  i = 1;
  while (i < argv.length) {
    const a = argv[i];
    if (a === '--title') {
      out.title = argv[++i];
    } else if (a === '--desc' || a === '--description') {
      out.desc = argv[++i];
    } else if (a === '--field') {
      const raw = argv[++i] || '';
      const parts = raw.split('|');
      const name = parts[0] || 'field';
      const inline = (parts[parts.length - 1] || '').toLowerCase() === 'true';
      const value = inline
        ? parts.slice(1, -1).join('|')
        : parts.slice(1, parts[parts.length - 1].toLowerCase() === 'false' ? -1 : undefined).join('|');
      out.fields.push({
        name: name.slice(0, 256),
        value: (value || '—').slice(0, 1024),
        inline,
      });
    } else if (a === '--raw-json') {
      out.raw = argv[++i];
    } else {
      die(`unknown arg: ${a}`);
    }
    i++;
  }
  return out;
}

/** Turn literal backslash-n / backslash-t into real newlines/tabs (fix webhook \\n). */
function unescapeText(s) {
  return String(s)
    .replace(/\\n/g, '\n')
    .replace(/\\t/g, '\t')
    .replace(/\\r/g, '\r');
}

function buildBody(opts) {
  if (opts.raw) {
    const parsed = JSON.parse(opts.raw);
    if (!parsed.username) parsed.username = 'PROMETHEUS';
    return parsed;
  }
  const kind = opts.kind;
  if (!kind || !(kind in COLORS)) {
    die(`kind must be one of: ${Object.keys(COLORS).join(', ')}`);
  }
  const title = opts.title || kind.toUpperCase();
  const embed = {
    title: unescapeText(title).slice(0, 256),
    color: COLORS[kind],
    footer: { text: 'PROMETHEUS orch' },
    timestamp: new Date().toISOString(),
  };
  if (opts.desc) embed.description = unescapeText(opts.desc).slice(0, 4096);
  if (opts.fields.length) {
    embed.fields = opts.fields.slice(0, 25).map((f) => ({
      name: unescapeText(f.name).slice(0, 256),
      value: unescapeText(f.value).slice(0, 1024),
      inline: !!f.inline,
    }));
  }
  return { username: 'PROMETHEUS', embeds: [embed] };
}

function post(url, body) {
  return new Promise((resolve, reject) => {
    const u = new URL(url);
    const lib = u.protocol === 'https:' ? https : http;
    const data = JSON.stringify(body);
    const req = lib.request(
      {
        hostname: u.hostname,
        path: u.pathname + u.search,
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(data),
        },
      },
      (res) => {
        let buf = '';
        res.on('data', (c) => (buf += c));
        res.on('end', () => {
          if (res.statusCode >= 200 && res.statusCode < 300) {
            resolve({ status: res.statusCode, body: buf });
          } else {
            reject(new Error(`Discord ${res.statusCode}: ${buf}`));
          }
        });
      }
    );
    req.on('error', reject);
    req.write(data);
    req.end();
  });
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  if (!opts.kind && !opts.raw) {
    die('usage: discord_notify.js <kind> [--title T] [--desc D] [--field "N|V|inline"]…');
  }
  const body = buildBody(opts);
  const result = await post(readWebhook(), body);
  console.log(`ok ${result.status}`);
}

main().catch((e) => {
  console.error(e.message || e);
  process.exit(1);
});
