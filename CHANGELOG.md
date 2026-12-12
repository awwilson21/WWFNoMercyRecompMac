# Changes relative to upstream — Mac (Apple Silicon) build

Everything below is additional macOS / Apple Silicon work on top of the
upstream release. The recompiled game code itself is unchanged, and no game
assets are included. Items are grouped by area; no personal details are
recorded here.

## Native Mac app integration

- System menu bar with launcher and settings actions (the game window itself
  is unchanged).
- "Return to Launcher" now ends a running session cleanly — threads park and
  saves flush — then relaunches the app into the launcher at the same
  window, so settings changes take effect on the next Start Game. With no
  game running it simply shows the launcher, as before.
- Saves are flushed on quit.

## Build and packaging

- The shader compiler bundled for Mac is selected automatically (Apple
  Silicon and Intel variants), with its library path set so it can run from
  both the build directory and an app bundle.
- The recompiled game code is compiled optimized in every configuration,
  including Debug. At no optimization its tail-call cycles overflow the
  host stack seconds into a match.
- The CRT filter runtime library and its shader presets are deployed beside
  the executable after building (build directory and app bundle layouts),
  with an executable-relative library search path.

## Renderer

- CRT presentation filter now works on Mac through the Metal backend,
  alongside the existing Windows backends.
- Fix for a Metal lifetime assert that froze the game on CRT presents: the
  filter chain runs on its own retained command buffer instead of sharing
  the renderer's unretained one (whose referenced objects could be released
  before commit).
- Frame interpolation with MSAA: generated frames publish only once the
  frame's layers are complete, and generation is suppressed while MSAA is
  active (the verified steady state; turning MSAA off re-enables it).
- Requested MSAA sample counts are honored.
- New bicubic present-filtering option.
- Smooth (interpolated) vertex normals for lit character draws.
- HDR output on Mac: display capability is read from the screen's extended
  dynamic range and presented through an scRGB swap chain; user-facing HDR
  wording is platform-neutral.
- Warning cleanup throughout.
- MSAA is no longer selectable, so frame generation is never suppressed
  by it (supersedes the MSAA suppression note above).

## Runtime

- New present-filtering configuration option (nearest / linear /
  pixel-scaling / bicubic), shared with the settings UI.
- Scheduler fix for a freeze in which every game thread stayed parked while
  audio and video interrupts kept ticking: the starvation valve is now also
  consulted when no priority swap applies, not only when a thread blocks.
- Stall watchdog on Mac: when enabled via environment variable, a freeze
  with no frame swap dumps every thread's stack (game threads, renderer and
  present threads included) to the log, then resumes the game. This is the
  diagnostic that identifies which thread is blocked.
- Warning cleanup and native-menu/save-on-quit plumbing.

## Settings UI

- Present-filtering option with presets.
- CRT filter options shown on Mac (its backend exists there); ray-tracing
  options hidden on Mac.
- HDR option descriptions are platform-neutral.
- Forced-launcher show/hide correctness fix.
- Rendering modes replace the Resolution / Downsampling / MSAA / Present
  Filtering options: Legacy, Native, SS 2x and SS 4x (not recommended).
  Rendering defaults to fullscreen Native; supersampling is the only
  remaining scaling quality choice.
- FPS Counter toggle shows the presented frames per second at the top
  left of the screen.
- Save Settings as Default: while on, Apply also records the current
  settings as the defaults used by new configs.

## Housekeeping

- Machine-local build tooling that lives beside the tree is ignored by
  version control; an empty placeholder file was removed.
- A vendored achievements parser conversion was made warning-clean.
