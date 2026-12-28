#!/bin/bash
set -euo pipefail

git fetch origin main "+refs/tags/*:refs/tags/*"
git checkout -B main origin/main
git clean -fd

version_gt() {
  local -a left right
  local i x y
  IFS=. read -ra left <<< "$1"
  IFS=. read -ra right <<< "$2"
  for i in 0 1 2; do
    x="${left[i]:-0}"
    y="${right[i]:-0}"
    x="${x%%[^0-9]*}"
    y="${y%%[^0-9]*}"
    [ -n "$x" ] || x=0
    [ -n "$y" ] || y=0
    if ((10#$x > 10#$y)); then
      return 0
    fi
    if ((10#$x < 10#$y)); then
      return 1
    fi
  done
  return 1
}

current_version=$(sed -n 's/^version: \([^+ ]*\).*/\1/p' pubspec.yaml | head -n1)
latest_tag=$(git tag --list 'v[0-9]*' --sort=-version:refname | head -n1)
latest_version="${latest_tag#v}"

if [ -n "$current_version" ] && { [ -z "$latest_version" ] || version_gt "$current_version" "$latest_version"; }; then
  tag="v$current_version"
  if ! git rev-parse --verify --quiet "refs/tags/$tag" >/dev/null; then
    echo "Publishing existing version $current_version as $tag"
    git tag "$tag" HEAD
    git push origin "$tag"
    echo "Released $tag"
    exit 0
  fi
fi

version=$(cog bump --dry-run --auto 2>/dev/null || true)
if [[ ! "$version" =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "No version bump required, skipping release"
  exit 0
fi
echo "Bumping to $version"

cog bump --auto --hook-profile ci

tag=$(git tag --points-at HEAD | head -n1)
if [ -z "$tag" ]; then
  echo "cog bump did not create a tag" >&2
  exit 1
fi

push_bump() {
  git push -o ci.skip origin HEAD:main
}

if ! push_bump; then
  echo "Main moved while bumping, rebasing onto latest origin/main"
  git fetch origin main "+refs/tags/*:refs/tags/*"
  git rebase origin/main
  git tag -f "$tag"
  push_bump
fi

git push origin "$tag"
echo "Released $tag"
