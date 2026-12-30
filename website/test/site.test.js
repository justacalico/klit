import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import test from "node:test";

import { downloadDefinitions } from "../releases.js";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const html = readFileSync(join(root, "index.html"), "utf8");
const css = readFileSync(join(root, "styles.css"), "utf8");
const script = readFileSync(join(root, "script.js"), "utf8");

test("index.html contains the revised landing page sections", () => {
  assert.match(html, /<title>Kilt - A proper image board client<\/title>/);
  assert.match(html, /<h1>A proper image board client\.<\/h1>/);
  assert.match(html, /id="features"/);
  assert.match(html, /id="download"/);
  assert.match(html, /id="privacy"/);
  assert.match(html, /data-primary-download/);
  assert.match(html, /href="\/klit\/app\/"/);
  assert.match(html, /type="module" src="\.\/script\.js"/);
});

test("removed copy and controls stay removed", () => {
  for (const text of [
    "Self21",
    "GitHub mirror",
    "SHA256 checksums",
    "All releases",
    "Changelog",
    "Custom feeds and subfeeds",
    "Desktop keyboard controls",
    "Multiple accounts and hosts",
    "View source",
    "E926, e621, and",
    "data-release-status",
  ]) {
    assert.equal(html.includes(text), false, `${text} should not appear`);
  }
});

test("the license is only mentioned in the footer", () => {
  const matches = html.match(/AGPL-3\.0 licensed/g) ?? [];
  assert.equal(matches.length, 1);
  assert.ok(html.indexOf("AGPL-3.0 licensed") > html.indexOf("<footer"));
});

test("every local file referenced by index.html exists", () => {
  const references = [...html.matchAll(/(?:href|src)="(\.\/[^"#?]+)"/g)].map((match) => match[1]);
  assert.ok(references.length > 0);

  for (const reference of references) {
    assert.ok(existsSync(join(root, reference)), `${reference} should exist`);
  }
});

test("every font referenced by styles.css exists", () => {
  const references = [...css.matchAll(/url\("(\.\/assets\/[^"]+)"\)/g)].map((match) => match[1]);
  assert.deepEqual(references.sort(), [
    "./assets/JetBrainsMono-Bold.ttf",
    "./assets/JetBrainsMono-Regular.ttf",
  ]);

  for (const reference of references) {
    assert.ok(existsSync(join(root, reference)), `${reference} should exist`);
  }
});

test("platform icons are present and referenced", () => {
  for (const icon of ["android.svg", "apple.svg", "linux.svg", "windows.svg"]) {
    assert.ok(existsSync(join(root, "assets/platforms", icon)), `${icon} should exist`);
  }

  const references = [...html.matchAll(/src="\.\/assets\/platforms\/([^"]+)"/g)].map((match) => match[1]);
  assert.deepEqual(references, [
    "android.svg",
    "apple.svg",
    "windows.svg",
    "apple.svg",
    "linux.svg",
    "linux.svg",
  ]);
});

test("download rows match the supported release keys and options", () => {
  const cards = [...html.matchAll(/data-download-card="([^"]+)"/g)].map((match) => ({
    key: match[1],
    index: match.index,
  }));
  assert.deepEqual(cards.map((card) => card.key).sort(), Object.keys(downloadDefinitions).sort());

  for (const [position, card] of cards.entries()) {
    const end = cards[position + 1]?.index ?? html.indexOf("</section>", card.index);
    const markup = html.slice(card.index, end);
    const options = [...markup.matchAll(/data-download-option="([^"]+)"/g)].map((match) => match[1]);
    assert.deepEqual(options, downloadDefinitions[card.key].options.map((option) => option.id));
  }

  assert.match(script, /collectReleaseDownloadOptions/);
  assert.match(script, /link\.hidden = !download\?\.url/);
});

test("the app preview is interactive and uses e621 image URLs", () => {
  assert.match(html, /data-preview-search/);
  assert.match(html, /data-preview-grid/);
  assert.match(html, /data-preview-detail/);
  assert.match(html, /data-preview-settings/);
  assert.match(script, /addEventListener\("input", filterCards\)/);
  assert.match(script, /addEventListener\("click", \(\) => openDetail\(card\)\)/);
  assert.match(script, /arrangeCards\(view\)/);

  const posts = [...html.matchAll(/class="post-card[^"]*"[^>]*data-post-id="(\d+)"/g)];
  assert.equal(posts.length, 6);

  const images = [...html.matchAll(/<img src="(https:\/\/static1\.e621\.net\/[^"]+)"/g)].map((match) => match[1]);
  assert.equal(images.length, 6);

  const sidebarButtons = [...html.matchAll(/class="sidebar-button/g)];
  assert.equal(sidebarButtons.length, 5);

  assert.equal(html.includes("size-tall"), false);
  assert.equal(html.includes("size-wide"), false);
  assert.match(css, /aspect-ratio: 1 \/ 1\.2;/);
  assert.match(css, /\.preview-shell \{[^}]*height: 610px;/);
  assert.match(css, /\.preview-scroll \{[^}]*overflow-y: auto;/);
  assert.equal((html.match(/class="settings-row"/g) ?? []).length, 11);
  assert.equal((html.match(/class="settings-switch/g) ?? []).length, 7);
  assert.match(script, /grid\.hidden = showSettings;/);
  assert.match(script, /settingsPanel\.hidden = !showSettings;/);
});

test("the landing page does not use unsupported dash punctuation", () => {
  for (const [name, content] of Object.entries({ html, css, script })) {
    assert.equal(content.includes("\u2013"), false, `${name} contains an en dash`);
    assert.equal(content.includes("\u2014"), false, `${name} contains an em dash`);
  }
});

test("release and source links are present", () => {
  assert.match(html, /https:\/\/github\.com\/justacalico\/klit\/releases\/latest/);
  assert.match(html, /https:\/\/gitlab\.com\/Openlyst\/klit/);
});
