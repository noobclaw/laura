// Platform layer for the web and iOS builds: empty on purpose. The App Store code (window.SpinNative) stays in ui.js
// behind __TAP__ checks. tools/build_taptap.py swaps this module for host-taptap.js with an esbuild plugin.
export {};
