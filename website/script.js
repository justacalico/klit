import {
  collectReleaseDownloadOptions,
  detectPlatform,
  latestReleaseApiUrl,
  releaseVersion,
  selectPrimaryDownload,
} from "./releases.js";

const primaryDownload = document.querySelector("[data-primary-download]");
const primaryDownloadLabel = document.querySelector("[data-primary-download-label]");
const releaseVersionElement = document.querySelector("[data-release-version]");

const viewCopy = {
  feed: ["Feed", "Safe-rated posts from e621"],
  popular: ["Popular", "Sorted by score"],
  following: ["Following", "Posts from followed searches"],
  history: ["History", "Recently viewed posts"],
  settings: ["Settings", "Appearance and interactions"],
};

function updateDownloadCards(downloadOptions) {
  for (const card of document.querySelectorAll("[data-download-card]")) {
    const key = card.getAttribute("data-download-card");
    const options = downloadOptions[key] ?? [];

    for (const link of card.querySelectorAll("[data-download-option]")) {
      const download = options.find((option) => option.id === link.getAttribute("data-download-option"));
      link.hidden = !download?.url;
      if (!download?.url) continue;

      link.href = download.url;
      link.title = download.name;
      link.setAttribute("aria-label", `Download ${download.name}`);
    }
  }
}

function updatePrimaryDownload(download, version) {
  if (!primaryDownload) return;
  if (download?.url) {
    primaryDownload.href = download.url;
    if (primaryDownloadLabel) {
      primaryDownloadLabel.textContent = `Download for ${download.platformLabel}`;
    }
  }
  if (releaseVersionElement && version) {
    releaseVersionElement.textContent = `Version ${version}`;
  }
}

async function loadLatestRelease() {
  try {
    const response = await fetch(latestReleaseApiUrl, {
      headers: { Accept: "application/vnd.github+json" },
    });
    if (!response.ok) return;

    const release = await response.json();
    const assets = Array.isArray(release.assets) ? release.assets : [];
    const version = releaseVersion(release.tag_name ?? "");
    const downloadOptions = collectReleaseDownloadOptions(assets);
    const platform = detectPlatform(navigator.userAgent, navigator.platform, navigator.maxTouchPoints);

    updatePrimaryDownload(selectPrimaryDownload(assets, platform), version);
    updateDownloadCards(downloadOptions);
  } catch {
    return;
  }
}

function initializePreview() {
  const grid = document.querySelector("[data-preview-grid]");
  if (!grid) return;

  const toolbar = document.querySelector(".preview-toolbar");
  const scroll = document.querySelector(".preview-scroll");
  const heading = document.querySelector("[data-preview-heading]");
  const settingsPanel = document.querySelector("[data-preview-settings]");
  const search = document.querySelector("[data-preview-search]");
  const count = document.querySelector("[data-preview-count]");
  const title = document.querySelector("[data-preview-title]");
  const subtitle = document.querySelector("[data-preview-subtitle]");
  const detail = document.querySelector("[data-preview-detail]");
  const detailImage = document.querySelector("[data-detail-image]");
  const detailTitle = document.querySelector("[data-detail-title]");
  const detailStats = document.querySelector("[data-detail-stats]");
  const detailTags = document.querySelector("[data-detail-tags]");
  const detailLink = document.querySelector("[data-detail-link]");
  const detailClose = document.querySelector("[data-detail-close]");
  const cards = [...grid.querySelectorAll(".post-card")];
  const originalOrder = [...cards];

  function updateCount() {
    if (!count) return;
    const visible = cards.filter((card) => !card.hidden).length;
    count.textContent = `${visible} ${visible === 1 ? "post" : "posts"}`;
  }

  function filterCards() {
    const query = (search?.value ?? "").trim().toLowerCase();
    const terms = query.split(/\s+/).filter(Boolean);

    for (const card of cards) {
      const haystack = `${card.dataset.tags ?? ""} ${card.dataset.alt ?? ""}`.toLowerCase();
      card.hidden = terms.some((term) => !haystack.includes(term));
    }
    updateCount();
  }

  function closeDetail() {
    if (!detail) return;
    detail.hidden = true;
    for (const card of cards) card.classList.remove("selected");
  }

  function openDetail(card) {
    if (!detail) return;
    const image = card.querySelector("img");
    const postId = card.dataset.postId;
    const score = Number(card.dataset.score ?? 0).toLocaleString();
    const favorites = Number(card.dataset.favs ?? 0).toLocaleString();

    for (const other of cards) other.classList.remove("selected");
    card.classList.add("selected");

    if (detailImage && image) {
      detailImage.src = image.src;
      detailImage.alt = image.alt;
    }
    if (detailTitle) detailTitle.textContent = `Post #${postId}`;
    if (detailStats) detailStats.textContent = `${score} score, ${favorites} favorites`;
    if (detailTags) detailTags.textContent = card.dataset.tags ?? "";
    if (detailLink) detailLink.href = `https://e621.net/posts/${postId}`;
    detail.hidden = false;
  }

  function arrangeCards(view) {
    let ordered = [...originalOrder];
    if (view === "popular") {
      ordered.sort((a, b) => Number(b.dataset.score ?? 0) - Number(a.dataset.score ?? 0));
    }
    if (view === "history") {
      ordered.reverse();
    }
    for (const card of ordered) grid.append(card);
  }

  for (const button of document.querySelectorAll("[data-view]")) {
    button.addEventListener("click", () => {
      const view = button.dataset.view;
      for (const other of document.querySelectorAll("[data-view]")) {
        other.classList.toggle("active", other === button);
      }
      const [nextTitle, nextSubtitle] = viewCopy[view] ?? viewCopy.feed;
      const showSettings = view === "settings";
      if (title) title.textContent = nextTitle;
      if (subtitle) subtitle.textContent = nextSubtitle;
      if (toolbar) toolbar.hidden = showSettings;
      if (heading) heading.hidden = showSettings;
      grid.hidden = showSettings;
      if (settingsPanel) settingsPanel.hidden = !showSettings;
      arrangeCards(view);
      closeDetail();
      if (scroll) scroll.scrollTop = 0;
    });
  }

  for (const card of cards) {
    card.addEventListener("click", () => openDetail(card));
  }

  search?.addEventListener("input", filterCards);
  detailClose?.addEventListener("click", closeDetail);
  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape") closeDetail();
  });

  filterCards();
}

initializePreview();
loadLatestRelease();
