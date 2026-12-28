# Cozy Look

An add-on for [Zenith](https://github.com/Zenith-3D-Team/Zenith), Factorio in 3D.

Cozy look for Zenith (Cozy Pastel, Sakura, Warm Storybook, Airy Sky, and Vibrant Cartoon presets) with adjustable contours, sky rim-lighting, warm/cool toning, Cozy skybox, and ambient petals & fireflies.

## Install

In the Zenith launcher open Add-ons, the Official tab, press Install, then switch it on. Or download
`cozy-shaders_<version>.zip` from Releases and put it in Zenith's Add-ons folder. Zenith up to 0.3.3 came with an
earlier version of this add-on, called Cozy shaders; from 0.3.4 it isn't in the download.

Switching it on shows the Cozy look at once (Zenith 0.3.4 or newer; before, pick it in Settings > Graphics > Look); switching it off brings back the look you had.

## The Cozy models

From 0.8.0 the zip carries the Cozy model pack in `models/` (needs Zenith 0.3.4 or newer for the models; an older
one shows the look alone). The models are drawn only under the Cozy look. Who made them and under what licence:
[CREDITS.md](CREDITS.md).

The pack is generated, not kept in this repository (about 120 MB of files): Zenith's
`tools/models/stylized/build_cozy_pack.py` writes it, and `tools/build_release.py` here puts it into the release zip:

    python tools/build_release.py --pack <Zenith's models/Cozy folder>

## Licence

GPL-3.0, as Zenith (see LICENSE).
