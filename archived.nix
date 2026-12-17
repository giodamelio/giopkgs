# Packages kept for reference but no longer built, checked or updated by CI.
#
# Archiving is only a CI-cost decision. Nothing is removed from the flake:
#
#   nix build .#<name>     works exactly as before
#   nix flake check        still covers archived packages locally
#   nix flake check --no-build   still evaluates them, so they cannot rot into
#                                syntax errors unnoticed
#
# Only the CI build matrix, the nightly update matrix, and the checks CI builds
# skip them. Trigger the Build Packages workflow manually with scope "all" or
# "archived-only" to build them on demand.
#
# The trade-off: an archived package stops being cached and will drift out of
# buildability over time, so reviving one may mean a repair job.
#
# Values are the reason for archiving — this file doubles as the record of what
# was packaged and why it was shelved.
{
  # solidtime = "stopped self-hosting it, 2026-05";

  e2ecp = "project dead: the e2ecp.com relay is offline, 2026-12";

  pounce-apk = "fixed-output Android build: ~7 min, needs the network, and its hash moves whenever an upstream Maven artifact does — build it on demand, 2026-08";

  screenpipe-app = "no longer used, and an expensive CI build, 2026-10";
  screenpipe-cli = "no longer used, and an expensive CI build, 2026-10";

  jo-camofox-browser = "replaced by redf0x1's camofox-browser fork, which runs a browser and fingerprint per user, 2026-11";

  steel-browser = "replaced by camofox-browser: one session at a time and JS-only stealth, 2026-11";
  steel-mcp = "only useful against steel-browser, which is archived, 2026-11";
}
