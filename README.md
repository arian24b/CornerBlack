# CornerBlack

Menu bar utility for Apple silicon Macs running macOS 13 or later.

Download [CornerBlack-arm64.zip](https://github.com/arian24b/CornerBlack/releases/latest/download/CornerBlack-arm64.zip), unzip it and move CornerBlack.app into Applications. Or install via Homebrew:

```sh
brew tap arian24b/tap
brew install --cask arian24b/tap/cornerblack
```

The app is ad-hoc signed and has no Apple notarization. Gatekeeper may require approval in System Settings → Privacy & Security after the first launch attempt. Only approve a build you trust.

Click the rectangle in the menu bar. **Always On** masks both lower display corners. **Smart** checks each display every 0.5 seconds for an on-screen normal window matching its full or usable area within 12 points per edge. A covered window can still match. **Off** hides both masks. Corner Radius controls the size in points. Masks stay at the physical screen edges even when the Dock is visible.

Use **Launch at Login** to start automatically. **Check for Updates…** checks GitHub Releases through Sparkle, which verifies the download with Ed25519. Automatic checks are disabled. Homebrew users can also run `brew upgrade --cask --greedy cornerblack`.

## Build and release

On an Apple silicon Mac with Xcode command line tools, run `bash build.sh`. This downloads the pinned Sparkle binary, checks its SHA-256, builds the app and runs geometry checks. Output is in build/.

Push a vX.Y.Z tag for a versioned Actions build. Review the commit and workflow before signing. On the Linux signing host with OpenSSL 3, Python 3 and GitHub CLI, run `bash release.sh X.Y.Z RUN_ID`. It expects a sibling homebrew-tap checkout and the matching private key outside both repositories. Review and push the generated cask separately. Keep a secure backup of the key. Losing it breaks update continuity.
