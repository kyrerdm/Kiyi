#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/checks build/module-cache
python3 Tests/check-localization.py
python3 Tests/check-fork.py
swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
  App/BoringNotchXPCHelper/KiyiGelgit.swift Tests/GelgitChecks.swift \
  -o build/checks/gelgit-checks
build/checks/gelgit-checks

swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
  App/boringNotch/private/KiyiFullscreenPolicy.swift Tests/FullscreenChecks.swift \
  -o build/checks/fullscreen-checks
build/checks/fullscreen-checks

# Requires a GUI WindowServer session; keep headless source checks usable.
if [ "${KIYI_RUNTIME_WINDOW_TESTS:-0}" = "1" ]; then
  swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
    App/boringNotch/private/KiyiFullscreenPanel.swift App/boringNotch/private/KiyiHitRegion.swift \
    App/boringNotch/private/KiyiFullscreenPolicy.swift \
    App/boringNotch/private/KiyiFullscreenWindows.swift Tests/FullscreenPanelChecks.swift \
    -o build/checks/fullscreen-panel-checks
  build/checks/fullscreen-panel-checks
else
  echo 'SKIP: GUI panel checks (enable with KIYI_RUNTIME_WINDOW_TESTS=1 in a WindowServer session)'
fi

swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
  App/boringNotch/MediaControllers/MediaControllerProtocol.swift \
  App/boringNotch/models/PlaybackState.swift App/boringNotch/MediaControllers/NowPlayingController.swift \
  Tests/SpotifyCommandStubs.swift Tests/SpotifyCommandChecks.swift \
  -o build/checks/spotify-command-checks
build/checks/spotify-command-checks

swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
  App/boringNotch/private/KiyiPresentationPolicy.swift Tests/PresentationChecks.swift \
  -o build/checks/presentation-checks
build/checks/presentation-checks
if [ "${KIYI_RUNTIME_WINDOW_TESTS:-0}" = "1" ]; then
  swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
    App/boringNotch/private/KiyiFlowLayout.swift Tests/DesignLayoutChecks.swift \
    -o build/checks/design-layout-checks
  build/checks/design-layout-checks "$PWD/build/checks/design-flow.png"
fi

swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
  App/boringNotch/private/KiyiCountdownState.swift Tests/CountdownChecks.swift \
  -o build/checks/countdown-checks
build/checks/countdown-checks
if [ "${KIYI_RUNTIME_WINDOW_TESTS:-0}" = "1" ]; then
  swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
    App/boringNotch/private/KiyiLockVisuals.swift App/boringNotch/private/KiyiLockHosting.swift Tests/LockDesignChecks.swift \
    -o build/checks/lock-design-checks
  build/checks/lock-design-checks "$PWD/build/checks/lock-clock"
fi
if [ "${KIYI_RUNTIME_WINDOW_TESTS:-0}" = "1" ]; then
  swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
    App/boringNotch/private/KiyiLockVisuals.swift App/boringNotch/private/KiyiLockPlayerLayout.swift \
    App/boringNotch/private/KiyiLockGeometry.swift App/boringNotch/private/KiyiLockHosting.swift \
    App/boringNotch/private/KiyiNativeClock.swift \
    Tests/LockPlayerChecks.swift -o build/checks/lock-player-checks
  build/checks/lock-player-checks "$PWD/build/checks/lock-player"
fi

swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
  App/boringNotch/private/KiyiNativeClock.swift Tests/NativeClockChecks.swift \
  -o build/checks/native-clock-checks
build/checks/native-clock-checks
