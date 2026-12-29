export const latestReleaseApiUrl = "https://api.github.com/repos/justacalico/klit/releases/latest";

export const downloadDefinitions = {
  android: {
    platformLabel: "Android",
    options: [
      { id: "apk", format: "APK", pattern: /^kilt-[^/]*\.apk$/i },
      { id: "aab", format: "AAB", pattern: /^kilt-[^/]*\.aab$/i },
    ],
  },
  ios: {
    platformLabel: "iOS",
    options: [
      { id: "ipa", format: "IPA", pattern: /^kilt-ios-[^/]*\.ipa$/i },
    ],
  },
  windows: {
    platformLabel: "Windows",
    options: [
      { id: "installer", format: "Installer", pattern: /^kilt-windows-x64-[^/]*-setup\.exe$/i },
      { id: "zip", format: "Zip", pattern: /^kilt-windows-x64-[^/]*\.zip$/i },
    ],
  },
  macos: {
    platformLabel: "macOS",
    options: [
      { id: "zip", format: "Zip", pattern: /^kilt-macos-[^/]*\.zip$/i },
    ],
  },
  "linux-x64": {
    platformLabel: "Linux x64",
    options: [
      { id: "appimage", format: "AppImage", pattern: /^kilt-linux-x86_64-[^/]*\.AppImage$/i },
      { id: "deb", format: "DEB", pattern: /^kilt-linux-amd64-[^/]*\.deb$/i },
      { id: "rpm", format: "RPM", pattern: /^kilt-linux-(?:x86_64|amd64)-[^/]*\.rpm$/i },
      { id: "zip", format: "Zip", pattern: /^kilt-linux-x64-[^/]*\.zip$/i },
    ],
  },
  "linux-arm64": {
    platformLabel: "Linux ARM64",
    options: [
      { id: "appimage", format: "AppImage", pattern: /^kilt-linux-aarch64-[^/]*\.AppImage$/i },
      { id: "deb", format: "DEB", pattern: /^kilt-linux-arm64-[^/]*\.deb$/i },
      { id: "rpm", format: "RPM", pattern: /^kilt-linux-arm64-[^/]*\.rpm$/i },
      { id: "zip", format: "Zip", pattern: /^kilt-linux-arm64-[^/]*\.zip$/i },
    ],
  },
};

export function detectPlatform(userAgent = "", platform = "", maxTouchPoints = 0) {
  const text = `${userAgent} ${platform}`.toLowerCase();

  if (text.includes("android")) return "android";
  if (/iphone|ipad|ipod/.test(text)) return "ios";
  if (text.includes("windows")) return "windows";
  if (text.includes("mac os") || text.includes("macos") || text.includes("macintel")) {
    return maxTouchPoints > 1 ? "ios" : "macos";
  }
  if (/linux/.test(text) && /aarch64|arm64/.test(text)) return "linux-arm64";
  if (text.includes("linux") || text.includes("x11")) return "linux-x64";

  return null;
}

export function releaseVersion(tagName = "") {
  return tagName.replace(/^v/i, "");
}

function assetName(asset) {
  return typeof asset === "string" ? asset : String(asset?.name ?? "");
}

function assetUrl(asset) {
  return typeof asset === "string" ? null : asset?.browser_download_url ?? null;
}

export function formatForAsset(name) {
  const lower = name.toLowerCase();
  if (lower.endsWith(".apk")) return "APK";
  if (lower.endsWith(".aab")) return "AAB";
  if (lower.endsWith(".ipa")) return "IPA";
  if (lower.endsWith("-setup.exe")) return "Installer";
  if (lower.endsWith(".exe")) return "EXE";
  if (lower.endsWith(".appimage")) return "AppImage";
  if (lower.endsWith(".deb")) return "DEB";
  if (lower.endsWith(".rpm")) return "RPM";
  if (lower.endsWith(".zip")) return "Zip";
  return "Download";
}

function downloadForAsset(key, definition, option, asset) {
  const name = assetName(asset);
  return {
    key,
    id: option.id,
    name,
    url: assetUrl(asset),
    format: option.format ?? formatForAsset(name),
    platformLabel: definition.platformLabel,
  };
}

function matchingAsset(assets, pattern) {
  return assets.find((candidate) => pattern.test(assetName(candidate)));
}

export function findReleaseAsset(assets, key) {
  const definition = downloadDefinitions[key];
  if (!definition || !Array.isArray(assets)) return null;

  for (const option of definition.options) {
    const asset = matchingAsset(assets, option.pattern);
    if (asset) return downloadForAsset(key, definition, option, asset);
  }

  return null;
}

export function findReleaseAssets(assets, key) {
  const definition = downloadDefinitions[key];
  if (!definition || !Array.isArray(assets)) return [];

  return definition.options.flatMap((option) => {
    const asset = matchingAsset(assets, option.pattern);
    return asset ? [downloadForAsset(key, definition, option, asset)] : [];
  });
}


export function collectReleaseDownloadOptions(assets) {
  return Object.fromEntries(
    Object.keys(downloadDefinitions).map((key) => [key, findReleaseAssets(assets, key)]),
  );
}

export function selectPrimaryDownload(assets, platform) {
  if (!platform) return null;
  return findReleaseAsset(assets, platform);
}
