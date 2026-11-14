# OxideTerm terminal dependency

Source: https://github.com/lollipopkit/xterm.dart
Pinned revision: `3e380e70dce3fc33e10f8bffb4b9ab97dd228272`.
The upstream MIT license is retained in LICENSE. Only library sources and tests
are vendored; the ServerBox application is not included.

Local changes cover synchronized-output rendering, emoji cluster widths,
IME Enter normalization, and routing all paste paths through the application's
confirmation callback. The host can also explicitly override remote cursor shape
and blink requests so a user's saved cursor preferences remain effective; this
is opt-in and existing callers still follow the remote program. Run the relevant
upstream tests from this directory.

Powerline separators U+E0B0–U+E0B7 are drawn against the same pixel-aligned cell
edges as the background spans, so their joins do not depend on font ascent.
