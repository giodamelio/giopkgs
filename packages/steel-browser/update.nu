#!/usr/bin/env -S nu --no-config-file
# nix-update cannot drive this package:
#
#   * the recorder extension's upstream lockfile has no `resolved`/`integrity`
#     fields, so a fixed copy is vendored and has to be regenerated;
#   * the prebuilt duckdb addon is pinned to the version in the root lockfile,
#     with one hash per architecture.

use ../../scripts/update.nu *
use ../../scripts/nix-edit.nu *

const REPO = "steel-dev/steel-browser"
const NPM_DEPS = {bind: "npmDeps", call: "fetchNpmDeps"}

const VERSION = {attr: "version"}
const SRC = {attr: "hash", under: [{bind: "src", call: "fetchFromGitHub"}]}
const DUCKDB_VERSION = {attr: "duckdbVersion"}
const DUCKDB_X64 = {attr: "hash", under: [{bind: "duckdbX64", call: "fetchurl"}]}
const DUCKDB_ARM64 = {attr: "hash", under: [{bind: "duckdbArm64", call: "fetchurl"}]}
const ROOT_NPM = {attr: "hash", under: [$NPM_DEPS], ident: {name: "${pname}-npm-deps"}}
const RECORDER_NPM = {attr: "hash", under: [$NPM_DEPS], ident: {name: "${pname}-recorder-npm-deps"}}

# Must match the node-v<ABI> segment of duckdbUrl in package.nix (Node 22).
def duckdb-url [version: string, arch: string]: nothing -> string {
  $"https://npm.duckdb.org/duckdb/duckdb-v($version)-node-v127-linux-($arch).tar.gz"
}

def fetch-lockfile [tag: string, path: string]: nothing -> path {
  let dest = (mktemp -d | path join "package-lock.json")
  fetch-text $"https://raw.githubusercontent.com/($REPO)/($tag)/($path)" | save -f $dest
  $dest
}

def main [] {
  let file = (pkg-file)
  let current = (open --raw $file | nix-read $VERSION)
  let release = (gh-latest-release $REPO)
  info $"current ($current), latest ($release.version)"
  if $release.version == $current {
    info "already up to date"
    return
  }
  let tag = $release.tag

  let root_lock = (fetch-lockfile $tag "package-lock.json")
  let duckdb_version = (open $root_lock | get -o packages."node_modules/duckdb".version)
  if $duckdb_version == null { die "duckdb is no longer in the root package-lock.json" }
  info $"duckdb ($duckdb_version)"

  let recorder_lock = (fetch-lockfile $tag "api/extensions/recorder/package-lock.json")
  let fix = (^npm-lockfile-fix $recorder_lock | complete)
  if $fix.exit_code != 0 { die $"npm-lockfile-fix failed:\n($fix.stderr)" }

  info "computing hashes"
  let src_hash = (nurl-hash $"https://github.com/($REPO)" $tag)
  let root_hash = (prefetch-npm $root_lock)
  let recorder_hash = (prefetch-npm $recorder_lock)
  let x64_hash = (prefetch-url (duckdb-url $duckdb_version "x64"))
  let arm64_hash = (prefetch-url (duckdb-url $duckdb_version "arm64"))

  let updated = (
    open --raw $file
    | nix-set $VERSION $release.version
    | nix-set $SRC $src_hash
    | nix-set $DUCKDB_VERSION $duckdb_version
    | nix-set $DUCKDB_X64 $x64_hash
    | nix-set $DUCKDB_ARM64 $arm64_hash
    | nix-set $ROOT_NPM $root_hash
    | nix-set $RECORDER_NPM $recorder_hash
  )

  if (dry-run) {
    info "dry run, not writing"
    print -n $updated
    return
  }

  let recorder_dest = (pkg-dir | path join "recorder-package-lock.json")
  with-rollback [$file $recorder_dest] {
    cp $recorder_lock $recorder_dest
    $updated | save -f $file
    nix-build (attr)
  }
  info $"updated to ($release.version)"
}
