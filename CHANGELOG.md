# Changelog

## 1.4.0 — 2026-12-15

- Print… (⌘P) opens macOS's print sheet for the image as it is on screen,
  rotated and flipped the same way. The image fills the paper, which starts
  out landscape for a wide image and portrait for a tall one; paper size,
  orientation and scale can be changed in the sheet. An animation prints the
  frame it is showing.
- The paper gets every pixel of the file in its own color profile. Nothing
  is decoded until you print, and no bitmap is kept while the sheet is open.
- While the sheet is open the menu commands leave the image alone, so the
  arrow keys and ⌘⌫ work in the sheet's own fields.

## 1.3.1 — 2026-10-29

- Finder's "Open With" lists Visor only once. Every build Xcode made
  (Release, test, benchmark and scratch copies) was registered as one more
  Visor; install.sh, package.sh, test.sh and benchmark.sh now unregister
  every copy except /Applications/Visor.app through the new
  scripts/forget-builds.sh.

## 1.3.0 — 2026-10-28

- Visor remembers the last window: the next image opens where that window
  was, at the same size, whether it is the same file or another one. A second
  window opened at the same time cascades from the first at that size.
- The very first window still fits the image. A window saved on a display
  that is no longer connected opens whole on the main one.
- Full screen never becomes the remembered size.

## 1.2.0 — 2026-10-25

- The title bar disappears into the image, as in Vids: the image fills the
  whole window, and the window buttons, the file name and its position in the
  folder fade in while the mouse moves and out two seconds after it stops.
  Nothing runs while the mouse is still.
- With no title bar to grab, dragging a fitted image moves the window
  (a zoomed-in image still pans).
- macOS can no longer quit Visor on its own while its only window is
  minimized or on another space (automatic termination is off).

## 1.1.0 — 2026-10-24

- Zoom obeys on the first press: from "zoom to fit", Actual Size (⌘0), Zoom
  In/Out, the mouse wheel, a pinch and the double-click used to need two tries
  (the double-click never zoomed in).
- Rotate and flip are now done by the GPU: instant at any size (a 108 MP
  photo at actual pixels took a quarter of a second) and with no extra copy of
  the image in memory. 16-bit grayscale images can be rotated.
- Zooming to actual pixels needs a third less memory (two copies of the image
  while decoding instead of three: 843 MB instead of 1.26 GB for 108 MP).
- Sharp pixels past 300 % now follow the bitmap actually shown, so a photo at
  100 % is never drawn as squares.
- The next image is no longer decoded again when you switch back to Visor.
- Unit tests (`./scripts/test.sh`) and CI on GitHub Actions.

## 1.0.0 — 2026-10-24

First release. A native Swift/AppKit image viewer written from scratch, using
qView 7.1 as the reference for behaviour (no qView code).

- Opens every format ImageIO decodes: JPEG, HEIC/HEIF, PNG, GIF, WebP, AVIF,
  TIFF, BMP, JPEG XL, camera RAW and more.
- Arrow keys walk the folder in Finder order; Home/End and ⌘↑/⌘↓ jump to the
  first or last image. The next image is decoded ahead, so most steps are instant.
- Pinch, ⌘+/⌘−, mouse wheel and double-click zoom; drag to pan; actual pixels
  (⌘0) and zoom to fit (⌘9). Zoomed-in pixels stay crisp.
- Rotate (⌘L/⌘R) and flip, view only. EXIF orientation is respected.
- Animated GIF, APNG, WebP and HEICS.
- HDR photos (gain maps, PQ/HLG) shown in HDR on HDR displays.
- Copy, Move to Trash (⌘⌫), Show in Finder, Open in Preview, full screen.
- Offers once to become the default image viewer (macOS asks you to confirm).
- Memory: a single window stays near 17 MB; 25 open windows stay under 45 MB.
