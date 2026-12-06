# Four-screen field layout

The matrix opens the shipping Level 1 scene in a real Godot 4.7.2 Compatibility window on software GL. Screens use portrait width × height.

| Screen | Window px | Official ppi | 48 dp in px |
|---|---:|---:|---:|
| Fold7 cover | 1080 × 2520 | 422 | 126.6 |
| Fold7 inner | 1968 × 2184 | 368 | 110.4 |
| Flip7 inner | 1080 × 2520 | 400 | 120.0 |
| Flip7 cover | 948 × 1048 | 342 | 102.6 |

Sources: [Samsung Global Fold7](https://news.samsung.com/global/samsung-galaxy-z-fold7-raising-the-bar-for-smartphones), [Samsung Global Flip7](https://news.samsung.com/global/samsung-galaxy-z-flip7-a-pocket-sized-ai-powerhouse-with-a-new-edge-to-edge-flexwindow), [Samsung US Flip7](https://news.samsung.com/us/samsung-galaxy-z-flip7-a-pocket-sized-ai-powerhouse-with-a-new-edge-to-edge-flexwindow/), [Samsung DE display specifications](https://www.samsung.com/de/support/mobile-devices/vergleich-galaxy-z-flip8-vs-galaxy-z-flip7/).

The audit intersects the HUD safe rectangle with the reported display safe area and clipping ancestors, avoiding reported cutouts. On both covers it additionally reserves a synthetic top strip of 24 dp. Fold7 inner reserves an 8 dp full-height crease centered on the viewport. These are test reservations. Device-specific camera holes, system bars, Android safe-area reporting, and sustained device 60 fps remain UNVERIFIED. Xvfb uses the starting cell density; all physical size assertions use the official table independently of desktop DPI. The native desktop HUD runs its ordinary desktop layout code.

Each cell inspects the opening, purchase feedback caption, settings, build prices, and the confirmation sheet, then exercises six real resize transitions. The included free-moving field permits purchases by contacting a plot. Its purchase confirmation is feedback text. The JSON identifies the state and control responsible for each failure. The screenshot is the opening in the starting cell. Reports and screenshots are retained for 14 days.
