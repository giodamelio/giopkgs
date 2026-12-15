#!/usr/bin/env -S nu --no-config-file
# nix-update handles hc-tui releases and Cargo dependencies. Ghostty is a git
# submodule omitted from GitHub source archives, so refresh its pin and the
# Zig archives only when that submodule moves upstream.

use ../../scripts/update.nu *
use ../../scripts/nix-edit.nu *

const REPO = "followcat/hc-tui"
const GHOSTTY_REPO = "ghostty-org/ghostty"
const VERSION = {attr: "version"}
const GHOSTTY_REV = {attr: "rev", under: [{bind: "ghostty", call: "fetchFromGitHub"}]}
const GHOSTTY_HASH = {attr: "hash", under: [{bind: "ghostty", call: "fetchFromGitHub"}]}
const TARGET_MANIFESTS = [
  "pkg/highway/build.zig.zon"
  "pkg/wuffs/build.zig.zon"
  "pkg/zlib/build.zig.zon"
  "pkg/translate-c/build.zig.zon"
]
const ROOT_DEPENDENCIES = ["uucode" "iterm2_themes"]

def external-dependencies [manifest: string]: nothing -> list<record> {
  let blocks = ($manifest | parse -r '(?ms)^[ \t]{8}\.(?<dependency>[A-Za-z_][A-Za-z0-9_]*)[ \t]*=[ \t]*\.\{[ \t]*\n(?<body>.*?)^[ \t]{8}\},')
  $blocks | each {|block|
    let urls = ($block.body | parse -r '(?m)^[ \t]*\.url[ \t]*=[ \t]*"(?<value>[^"]+)"[,;]')
    let hashes = ($block.body | parse -r '(?m)^[ \t]*\.hash[ \t]*=[ \t]*"(?<value>[^"]+)"[,;]')
    if ($urls | is-empty) and ($hashes | is-empty) {
      null
    } else if (($urls | length) != 1) or (($hashes | length) != 1) {
      die $"dependency ($block.dependency) has an incomplete or ambiguous URL/hash in build.zig.zon"
    } else {
      {
        dependency: $block.dependency
        name: $hashes.0.value
        url: $urls.0.value
      }
    }
  } | compact
}

def prefetch-zig-dependencies [ghostty_src: path]: nothing -> list<record> {
  let root_manifest = (open --raw ($ghostty_src | path join "build.zig.zon"))
  let root_deps = (external-dependencies $root_manifest | where dependency in $ROOT_DEPENDENCIES)
  for name in $ROOT_DEPENDENCIES {
    if (($root_deps | where dependency == $name) | is-empty) {
      die $"Ghostty build.zig.zon has no URL dependency named ($name)"
    }
  }

  mut queue = $root_deps
  for manifest in $TARGET_MANIFESTS {
    let path = ($ghostty_src | path join $manifest)
    if not ($path | path exists) { die $"Ghostty dependency manifest missing: ($manifest)" }
    $queue = ($queue | append (external-dependencies (open --raw $path)))
  }

  let temp = (^mktemp -d | str trim)
  mut resolved = []
  try {
    while ($queue | is-not-empty) {
      let dependency = ($queue | first)
      $queue = ($queue | skip 1)

      let same_name = ($resolved | where name == $dependency.name)
      if ($same_name | is-not-empty) {
        if ($same_name.0.url != $dependency.url) {
          die $"Zig package hash name ($dependency.name) points to multiple URLs"
        }
        continue
      }

      let fetched = (^nix store prefetch-file --json $dependency.url | complete)
      if $fetched.exit_code != 0 {
        die $"could not fetch Zig dependency ($dependency.dependency): ($fetched.stderr | str trim)"
      }
      let archive = ($fetched.stdout | from json)
      $resolved = ($resolved | append {
        name: $dependency.name
        url: $dependency.url
        hash: $archive.hash
      })

      let unpacked = ($temp | path join $dependency.name)
      mkdir $unpacked
      let extracted = (^tar -xf $archive.storePath -C $unpacked --strip-components=1 | complete)
      if $extracted.exit_code != 0 {
        die $"could not inspect Zig dependency ($dependency.dependency): ($extracted.stderr | str trim)"
      }

      let manifests = (^find $unpacked -name build.zig.zon | complete)
      if $manifests.exit_code != 0 {
        die $"could not inspect manifest in Zig dependency ($dependency.dependency)"
      }
      for manifest in ($manifests.stdout | lines) {
        $queue = ($queue | append (external-dependencies (open --raw $manifest)))
      }
    }
  } catch {|err|
    ^rm -rf $temp
    error make $err.raw
  }
  ^rm -rf $temp
  $resolved | sort-by name
}

def main [] {
  let file = (pkg-file)
  let zig_file = (pkg-dir | path join "zig-deps.json")
  let original = (open --raw $file)
  let current_version = ($original | nix-read $VERSION)
  let current_ghostty_rev = ($original | nix-read $GHOSTTY_REV)
  let release = (gh-latest-release $REPO)
  let submodule = (http get $"https://api.github.com/repos/($REPO)/contents/vendor/ghostty?ref=($release.tag)")
  if $submodule.type != "submodule" {
    die $"vendor/ghostty at ($release.tag) is a ($submodule.type), not a submodule"
  }

  let ghostty_rev = $submodule.sha
  let version_changed = $release.version != $current_version
  let ghostty_changed = $ghostty_rev != $current_ghostty_rev
  if not $version_changed and not $ghostty_changed {
    info "already up to date"
    return
  }

  if $version_changed { info $"hc-tui ($current_version) -> ($release.version)" }
  if $ghostty_changed { info $"Ghostty submodule ($current_ghostty_rev) -> ($ghostty_rev)" }

  let ghostty_updates = if $ghostty_changed {
    let ghostty_src = (^nix flake prefetch --json $"github:($GHOSTTY_REPO)/($ghostty_rev)" | complete)
    if $ghostty_src.exit_code != 0 {
      die $"could not fetch Ghostty ($ghostty_rev): ($ghostty_src.stderr | str trim)"
    }
    let source = ($ghostty_src.stdout | from json)
    {
      rev: $ghostty_rev
      hash: (nurl-hash $"https://github.com/($GHOSTTY_REPO)" $ghostty_rev)
      dependencies: (prefetch-zig-dependencies $source.storePath)
    }
  } else {
    null
  }

  if (dry-run) {
    if $version_changed { info "dry run: would run nix-update for the hc-tui release" }
    if $ghostty_updates != null {
      info "dry run: would update the Ghostty source pin and Zig dependency archives"
      print ($ghostty_updates | get dependencies | to json --indent 2)
    }
    return
  }

  with-rollback [$file $zig_file] {
    if $version_changed { run-nix-update }
    if $ghostty_updates != null {
      let updated = (
        open --raw $file
        | nix-set $GHOSTTY_REV $ghostty_updates.rev
        | nix-set $GHOSTTY_HASH $ghostty_updates.hash
      )
      $updated | save -f $file
      $"($ghostty_updates.dependencies | to json --indent 2)(char nl)" | save -f $zig_file
    }
  }
  info "hc-tui update complete"
}
