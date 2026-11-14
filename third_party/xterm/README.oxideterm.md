# OxideTerm terminal dependency

Source: https://github.com/lollipopkit/xterm.dart
Pinned revision: `3e380e70dce3fc33e10f8bffb4b9ab97dd228272`.
The upstream MIT license is retained in LICENSE. Only library sources and tests
are vendored; the ServerBox application is not included.

Local changes cover synchronized-output rendering, emoji cluster widths,
IME Enter normalization, and routing all paste paths through the application's
confirmation callback. Run the relevant upstream tests from this directory.
