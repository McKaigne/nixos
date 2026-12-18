# Builds the unpacked MV3 `modus-web` Chromium extension derivation.
# Leading underscore prevents import-tree from auto-importing this as a module.
{
  pkgs,
  variant ? "helium",
}: let
  tokens = import ./_tokens.nix;
  registry = import ./_registry.nix;
  blocklist = import ./_blocklist.nix;

  tokensCss =
    if variant == "librewolf"
    then tokens.tokensLibrewolfCss
    else tokens.tokensHeliumCss;

  # 2048-bit RSA public key (DER base64) for deterministic Extension ID across rebuilds.
  extensionKey = "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAvDPASe5cwtmSPt29SMGFo7js2cL91NKilNzT8f1ZsS1mMaDjgepHt7nRrmQfcOQHiTrolste6wggY2Iov/grXcQfv2uAy9mwgcWu9ASDYq3zqYd4dclMU82eZzt6mC0+ZdA82/0VAOOrrf/i39D2cQAsUqZxuK5EOeNgEc+LCW7VpIunDq2nZU7UK9sjaSk1/dTtJsOdgGzMRZ02RG6fv105Xlvm3KLBvUY3FMBkCiwnI/xPNT5v+t6N/lDHlUhw5R/5Z2J7DhB/TZHpFMHQXUgG736WW9giBYIRjHvVXEgavF6VjhNqkDlaPgaluRnN7/BlnXO3fOSKrfqins6BXwIDAQAB";

  manifest = {
    manifest_version = 3;
    name = "Modus Web";
    version = "1.0.0";
    description = "Modus Vivendi Tinted theme for the web.";
    key = extensionKey;
    permissions = [
      "storage"
      "activeTab"
    ];
    action = {
      default_popup = "popup.html";
      default_title = "Modus Web";
    };
    content_scripts =
      [
        {
          matches = ["<all_urls>"];
          exclude_matches = blocklist.excludeMatches;
          css = ["tokens.css"];
          js = ["pause-sync.js"];
          run_at = "document_start";
        }
        {
          matches = ["<all_urls>"];
          exclude_matches = blocklist.excludeMatches;
          css = map (e: e.file) registry.engines;
          run_at = "document_start";
        }
      ]
      ++ (map (s: {
        inherit (s) matches;
        exclude_matches = blocklist.excludeMatches;
        css = [s.file];
        run_at = "document_start";
      })
      registry.sites)
      ++ [
        {
          matches = ["<all_urls>"];
          exclude_matches = registry.curatedMatches ++ blocklist.excludeMatches;
          css = ["fallback.css"];
          js = ["fallback.js"];
          run_at = "document_start";
        }
      ];
  };

  manifestJson = pkgs.writeText "manifest.json" (builtins.toJSON manifest);
  tokensFile = pkgs.writeText "tokens.css" tokensCss;
in
  pkgs.runCommand "modus-web" {} ''
    mkdir -p "$out/engines" "$out/sites"
    cp ${manifestJson} "$out/manifest.json"
    cp ${tokensFile} "$out/tokens.css"
    cp ${./fallback.css} "$out/fallback.css"
    cp ${./fallback.js} "$out/fallback.js"
    cp ${./pause-sync.js} "$out/pause-sync.js"
    cp ${./popup.html} "$out/popup.html"
    cp ${./popup.css} "$out/popup.css"
    cp ${./popup.js} "$out/popup.js"
    cp -r --no-preserve=mode ${./engines}/. "$out/engines/"
    cp -r --no-preserve=mode ${./sites}/. "$out/sites/"
  ''
