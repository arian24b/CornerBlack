#!/bin/bash
# Run from the checkout on the signing machine after reviewing the tagged commit.
set -euo pipefail
version=$1
run=$2
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ $run =~ ^[0-9]+$ ]]
tag=v$version
test "$(gh run view "$run" --json headSha,conclusion -q 'select(.conclusion=="success")|.headSha')" = "$(git rev-parse "$tag^{commit}")"
key=../.cornerblack-signing/update.pem
test "$(openssl pkey -in "$key" -pubout -outform DER | tail -c 32 | base64)" = "$(cat public.key)"
dir=build/$run
mkdir -p "$dir"
gh run download "$run" -n CornerBlack-arm64 -D "$dir"
zip=$dir/CornerBlack-arm64.zip
python3 - "$zip" "$version" <<'PY'
import plistlib, sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    assert z.testzip() is None
    data = plistlib.loads(z.read('CornerBlack.app/Contents/Info.plist'))
    assert data['CFBundleVersion'] == sys.argv[2]
    assert data['SUPublicEDKey'] == open('public.key').read().strip()
    assert z.read('CornerBlack.app/Contents/MacOS/CornerBlack')[:8] == bytes.fromhex('cffaedfe0c000001')
PY
openssl pkeyutl -sign -inkey "$key" -rawin -in "$zip" -out "$dir/signature"
openssl pkey -in "$key" -pubout -out "$dir/key.pub"
openssl pkeyutl -verify -pubin -inkey "$dir/key.pub" -rawin -in "$zip" -sigfile "$dir/signature"
url=https://github.com/arian24b/CornerBlack
cat > "$dir/appcast.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0">
<channel><title>CornerBlack</title><item>
<title>CornerBlack $version</title>
<sparkle:version>$version</sparkle:version>
<sparkle:shortVersionString>$version</sparkle:shortVersionString>
<sparkle:minimumSystemVersion>13.0</sparkle:minimumSystemVersion>
<enclosure url="$url/releases/download/$tag/CornerBlack-arm64.zip" length="$(stat -c%s "$zip")" type="application/octet-stream" sparkle:edSignature="$(base64 -w0 "$dir/signature")"/>
</item></channel></rss>
XML
gh release create "$tag" "$zip" "$dir/appcast.xml" --verify-tag --title "CornerBlack $version" --notes "Apple silicon · macOS 13+. Extract and move CornerBlack to Applications. Ad-hoc signed, without Apple notarization. Updates signed with Ed25519."
cat > ../homebrew-tap/Casks/cornerblack.rb <<RUBY
cask "cornerblack" do
  version "$version"
  sha256 "$(sha256sum "$zip" | cut -d' ' -f1)"

  url "$url/releases/download/v#{version}/CornerBlack-arm64.zip"
  name "CornerBlack"
  desc "Black lower screen corners with automatic maximized window detection"
  homepage "$url"

  auto_updates true
  depends_on arch: :arm64
  depends_on macos: ">= :ventura"

  app "CornerBlack.app"

  uninstall quit: "com.arian24b.CornerBlack"
  zap trash: "~/Library/Preferences/com.arian24b.CornerBlack.plist"
end
RUBY
