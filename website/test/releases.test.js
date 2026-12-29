import assert from "node:assert/strict";
import test from "node:test";

import {
  collectReleaseDownloadOptions,
  detectPlatform,
  findReleaseAsset,
  findReleaseAssets,
  formatForAsset,
  releaseVersion,
  selectPrimaryDownload,
} from "../releases.js";

const names = [
  "kilt-12.0.0-2026-10-08.aab",
  "kilt-12.0.0-2026-10-08.apk",
  "kilt-ios-12.0.0-2026-10-08.ipa",
  "kilt-linux-aarch64-12.0.0-2026-10-08.AppImage",
  "kilt-linux-amd64-12.0.0-2026-10-08.deb",
  "kilt-linux-amd64-12.0.0-2026-10-08.rpm",
  "kilt-linux-arm64-12.0.0-2026-10-08.deb",
  "kilt-linux-arm64-12.0.0-2026-10-08.rpm",
  "kilt-linux-arm64-12.0.0-2026-10-08.zip",
  "kilt-linux-x64-12.0.0-2026-10-08.zip",
  "kilt-linux-x86_64-12.0.0-2026-10-08.AppImage",
  "kilt-macos-12.0.0-2026-10-08.zip",
  "kilt-windows-x64-12.0.0-2026-10-08-setup.exe",
  "kilt-windows-x64-12.0.0-2026-10-08.zip",
  "SHA256SUMS.txt",
];

const assets = names.map((name) => ({
  name,
  browser_download_url: `https://example.com/downloads/${name}`,
}));

test("detectPlatform identifies mobile platforms before desktop platforms", () => {
  assert.equal(detectPlatform("Mozilla/5.0 (Linux; Android 15; Pixel 9)"), "android");
  assert.equal(detectPlatform("Mozilla/5.0 (iPhone; CPU iPhone OS 19_0 like Mac OS X)"), "ios");
});

test("detectPlatform identifies desktop platforms", () => {
  assert.equal(detectPlatform("Mozilla/5.0 (Windows NT 10.0; Win64; x64)"), "windows");
  assert.equal(detectPlatform("Mozilla/5.0 (Macintosh; Intel Mac OS X 15_0)", "MacIntel"), "macos");
  assert.equal(detectPlatform("Mozilla/5.0 (Macintosh; Intel Mac OS X 15_0)", "MacIntel", 5), "ios");
  assert.equal(detectPlatform("Mozilla/5.0 (X11; Linux x86_64)", "Linux x86_64"), "linux-x64");
  assert.equal(detectPlatform("Mozilla/5.0 (X11; Linux aarch64)", "Linux aarch64"), "linux-arm64");
  assert.equal(detectPlatform("unknown"), null);
});

test("findReleaseAsset selects the user installable Android APK", () => {
  const download = findReleaseAsset(assets, "android");

  assert.equal(download.name, "kilt-12.0.0-2026-10-08.apk");
  assert.equal(download.format, "APK");
  assert.equal(download.url, "https://example.com/downloads/kilt-12.0.0-2026-10-08.apk");
});

test("findReleaseAsset prefers the Windows installer over the zip", () => {
  const download = findReleaseAsset(assets, "windows");

  assert.equal(download.name, "kilt-windows-x64-12.0.0-2026-10-08-setup.exe");
  assert.equal(download.format, "Installer");
});

test("findReleaseAsset prefers Linux AppImages and falls back in order", () => {
  assert.equal(findReleaseAsset(assets, "linux-x64").name, "kilt-linux-x86_64-12.0.0-2026-10-08.AppImage");
  assert.equal(findReleaseAsset(assets, "linux-arm64").name, "kilt-linux-aarch64-12.0.0-2026-10-08.AppImage");

  const withoutAppImages = assets.filter((asset) => !asset.name.endsWith(".AppImage"));
  assert.equal(findReleaseAsset(withoutAppImages, "linux-x64").name, "kilt-linux-amd64-12.0.0-2026-10-08.deb");
  assert.equal(findReleaseAsset(withoutAppImages, "linux-arm64").name, "kilt-linux-arm64-12.0.0-2026-10-08.deb");
});


test("findReleaseAssets returns every Android package", () => {
  const downloads = findReleaseAssets(assets, "android");

  assert.deepEqual(downloads.map((download) => download.id), ["apk", "aab"]);
  assert.deepEqual(downloads.map((download) => download.format), ["APK", "AAB"]);
});

test("findReleaseAssets returns every Windows and Linux package", () => {
  assert.deepEqual(findReleaseAssets(assets, "windows").map((download) => download.id), ["installer", "zip"]);
  assert.deepEqual(findReleaseAssets(assets, "linux-x64").map((download) => download.id), ["appimage", "deb", "rpm", "zip"]);
  assert.deepEqual(findReleaseAssets(assets, "linux-arm64").map((download) => download.id), ["appimage", "deb", "rpm", "zip"]);
});

test("collectReleaseDownloadOptions groups every artifact by platform", () => {
  const downloads = collectReleaseDownloadOptions(assets);

  assert.deepEqual(Object.keys(downloads), ["android", "ios", "windows", "macos", "linux-x64", "linux-arm64"]);
  assert.equal(downloads.android.length, 2);
  assert.equal(downloads.windows.length, 2);
  assert.equal(downloads["linux-x64"].length, 4);
  assert.equal(downloads["linux-arm64"].length, 4);
  assert.equal(downloads["linux-arm64"][2].url, "https://example.com/downloads/kilt-linux-arm64-12.0.0-2026-10-08.rpm");
});

test("selectPrimaryDownload returns the detected platform download", () => {
  const download = selectPrimaryDownload(assets, "macos");

  assert.equal(download.name, "kilt-macos-12.0.0-2026-10-08.zip");
  assert.equal(download.platformLabel, "macOS");
  assert.equal(selectPrimaryDownload(assets, null), null);
});

test("releaseVersion strips a leading v", () => {
  assert.equal(releaseVersion("v12.0.0"), "12.0.0");
  assert.equal(releaseVersion("12.0.0"), "12.0.0");
});

test("formatForAsset names common artifact formats", () => {
  assert.equal(formatForAsset("example.apk"), "APK");
  assert.equal(formatForAsset("example.aab"), "AAB");
  assert.equal(formatForAsset("example.ipa"), "IPA");
  assert.equal(formatForAsset("example-setup.exe"), "Installer");
  assert.equal(formatForAsset("example.exe"), "EXE");
  assert.equal(formatForAsset("example.AppImage"), "AppImage");
  assert.equal(formatForAsset("example.deb"), "DEB");
  assert.equal(formatForAsset("example.rpm"), "RPM");
  assert.equal(formatForAsset("example.zip"), "Zip");
  assert.equal(formatForAsset("example.bin"), "Download");
});
