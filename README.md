# Kazumi CleanGrid
Unofficial modified Kazumi 2.5.1 for iOS, 2026-12-26. GPL v3, see LICENSE.
Includes a Liquid Glass tab bar, Bangumi progress controls and unobstructed posters. Removes danmaku from playback.
Source: https://github.com/Predidit/Kazumi/tree/3f28ae8b90579a71b5d28e3c7e588fb578c78566
Apply navigation.patch to that revision with git apply. Run build-kazumi.sh from the patched checkout with the Flutter and Xcode environment described in .github/workflows/ios.yml.
Account requests use official HTTPS by default. Cached episodes remain playable during timeouts.
