#!/usr/bin/env -S nu --no-config-file
# Update the per-platform binary archives from the latest GitHub release.

use ../../scripts/update.nu *

const REPO = "followcat/hc-tui"
const ARCHIVES = {
  "x86_64-linux": "x86_64-unknown-linux-musl"
  "aarch64-linux": "aarch64-unknown-linux-musl"
  "x86_64-darwin": "x86_64-apple-darwin"
  "aarch64-darwin": "aarch64-apple-darwin"
}

def main [] {
  let current = (open (pkg-dir | path join "sources.json") | get version)
  let rel = (gh-latest-release $REPO)

  if $rel.version == $current {
    info "already up to date"
    return
  }

  let sums_asset = ($rel.assets | where name == "sha256sums.txt")
  if ($sums_asset | is-empty) { die $"($rel.tag) has no sha256sums.txt" }
  let checksums = (
    fetch-text ($sums_asset | first | get browser_download_url)
    | lines
    | parse -r '^(?<hash>[0-9a-f]{64})\s+(?<name>\S+)$'
    | reduce --fold {} {|row, acc| $acc | insert $row.name $row.hash}
  )

  let assets = (
    $ARCHIVES
    | transpose system triple
    | each {|entry|
      let name = $"hc-tui-($rel.version)-($entry.triple).tar.gz"
      let release_asset = ($rel.assets | where name == $name)
      if ($release_asset | is-empty) { die $"($rel.tag) has no ($name)" }
      let hex = ($checksums | get -o $name)
      if $hex == null { die $"sha256sums.txt has no checksum for ($name)" }
      {
        system: $entry.system
        value: {
          url: ($release_asset | first | get browser_download_url)
          hash: (sri-of $hex)
        }
      }
    }
    | reduce --fold {} {|entry, acc| $acc | insert $entry.system $entry.value}
  )

  let sources = {version: $rel.version, tag: $rel.tag, assets: $assets}
  if (dry-run) {
    info "dry run, not writing sources.json"
    print ($sources | to json)
    return
  }

  $"($sources | to json)(char nl)" | save -f (pkg-dir | path join "sources.json")
  info $"updated to ($rel.version)"
}
