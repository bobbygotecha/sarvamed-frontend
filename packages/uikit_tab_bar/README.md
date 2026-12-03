# uikit_tab_bar (vendored)

A copy of [uikit_tab_bar](https://github.com/lorenzkromer/uikit_tab_bar) 0.5.0
(MIT, Lorenz Kromer), the native iOS 26 Liquid Glass tab bar for Flutter.

One change: `UITab.selectedImage` is compiled only with the iOS 27 SDK
(`#if compiler(>=6.4)`), because the iOS 26.x SDKs don't declare it and the
original guard (`compiler(>=6.2.1)`) let it through, which broke the build.

Also for SarvaMed:
- `UIKitTabBarStyle.unselectedColor` (sets `unselectedItemTintColor` and the
  normal title color).
- Image icons are used as they are (`.alwaysOriginal`), not as templates, so
  the app's colored icons keep their colors under Liquid Glass.
