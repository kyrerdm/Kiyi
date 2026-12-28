#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/checks build/module-cache
python3 Tests/check-localization.py
python3 Tests/check-fork.py

swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
  App/boringNotch/private/KiyiAppLockCredentials.swift Tests/AppLockChecks.swift \
  -o build/checks/app-lock-checks
build/checks/app-lock-checks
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
    App/boringNotch/extensions/PanGesture.swift App/boringNotch/models/SharingStateManager.swift \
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
    App/boringNotch/private/KiyiLockVisuals.swift App/boringNotch/private/KiyiLockPlayerLayout.swift \
    App/boringNotch/private/KiyiLockGeometry.swift App/boringNotch/private/KiyiLockHosting.swift \
    Tests/LockPlayerChecks.swift -o build/checks/lock-player-checks
  build/checks/lock-player-checks "$PWD/build/checks/lock-player"
fi


if [ "${KIYI_RUNTIME_WINDOW_TESTS:-0}" = "1" ]; then
  swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
    App/boringNotch/private/KiyiMatrixRenderer.swift App/boringNotch/private/KiyiMatrixSnapshot.swift \
    App/MatrisScreenSaver/MatrisScreenSaver.swift -framework ScreenSaver \
    Tests/MatrixChecks.swift -o build/checks/matrix-checks
  build/checks/matrix-checks "$PWD/build/checks/matrix"
fi

swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
  App/BoringNotchXPCHelper/KiyiKeyboardCleaningService.swift Tests/KeyboardCleaningChecks.swift \
  -o build/checks/keyboard-cleaning-checks
build/checks/keyboard-cleaning-checks

if [ "${KIYI_RUNTIME_WINDOW_TESTS:-0}" = "1" ]; then
  swiftc -parse-as-library -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
    Tests/SaverBundleChecks.swift -framework ScreenSaver -o build/checks/saver-bundle-checks
  build/checks/saver-bundle-checks "${KIYI_TEST_APP:-$PWD/build/Kıyı.app}/Contents/Resources/Kıyı Matris.saver"
fi

swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
  App/boringNotch/private/KiyiCalendarStore.swift Tests/CalendarChecks.swift -framework EventKit \
  -o build/checks/calendar-checks
build/checks/calendar-checks

if [ "${KIYI_RUNTIME_WINDOW_TESTS:-0}" = "1" ]; then
  kiyi_calendar_products="$PWD/build/ReleaseDerived/Build/Products/Release"
  if [ ! -f "$kiyi_calendar_products/Defaults.o" ]; then
    kiyi_calendar_products="$PWD/build/ForkDerived/Build/Products/Debug"
  fi
  if [ -f "$kiyi_calendar_products/Defaults.o" ]; then
    swiftc -D KIYI_LAYOUT_CHECKS -swift-version 5 -module-cache-path "$PWD/build/module-cache" \
      -I "$kiyi_calendar_products" App/boringNotch/private/KiyiCalendarStore.swift \
      App/boringNotch/private/KiyiCalendarPanel.swift App/boringNotch/private/KiyiLockHosting.swift Tests/CalendarLayoutChecks.swift \
      "$kiyi_calendar_products/Defaults.o" -framework EventKit -o build/checks/calendar-layout-checks
    KIYI_TEST_APP="${KIYI_TEST_APP:-$PWD/build/Kıyı.app}" build/checks/calendar-layout-checks "$PWD/build/checks/calendar-layout"
  else
    echo 'SKIP: calendar UI snapshots require a completed Xcode build with Defaults.o'
  fi
fi

if [ "${KIYI_RUNTIME_WINDOW_TESTS:-0}" = "1" ]; then
  kiyi_navigation_products="$PWD/build/ReleaseDerived/Build/Products/Release"
  if [ ! -f "$kiyi_navigation_products/Defaults.o" ]; then
    kiyi_navigation_products="$PWD/build/ForkDerived/Build/Products/Debug"
  fi
  swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" -I "$kiyi_navigation_products" \
    App/boringNotch/private/KiyiPanelLayoutPolicy.swift App/boringNotch/private/KiyiFullscreenPanel.swift \
    App/boringNotch/private/KiyiHitRegion.swift App/boringNotch/private/KiyiLockHosting.swift \
    App/boringNotch/models/BoringViewModel.swift Tests/PanelNavigationStubs.swift Tests/PanelNavigationChecks.swift \
    "$kiyi_navigation_products/Defaults.o" -o build/checks/panel-navigation-checks
  build/checks/panel-navigation-checks
fi
