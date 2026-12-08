Soft Skies
11 equirectangular sky panoramas (skyboxes) for games and 3D scenes
PNG - 8-bit RGB - 2:1 - CC0
by Sheetwise Studio

FILES (skies/)
Name pattern: sky_<mood>_<width>x<height>.png
Every sky comes in two sizes: 4096x2048 and 2048x1024 (same sky, less detail).

File name part   Mood       Look
day_clear        day        blue sky, high sun, a few thin wisps
day_cumulus      day        blue sky full of small puffy clouds
sunset_warm      sunset     orange glow, sun on the horizon, lit streak clouds
sunset_pink      sunset     pink and violet after the sun has set, thin streaks
dawn_pastel      dawn       soft pink-lavender morning, low sun, faint clouds
overcast_grey    overcast   flat grey cloud cover, soft light
storm_dusk       storm      dark heavy clouds, dim brown light at the horizon
twilight_blue    twilight   blue hour, deep blue zenith, faint stars
night_stars      night      clear night, star field with a milky band
night_moon       night      moonlit night, scattered thin clouds, stars
aurora_night     aurora     green and violet aurora curtains, stars

About the panoramas
- Equirectangular (latitude-longitude) mapping: the full 360 degrees around,
  zenith at the top row, nadir at the bottom row. The left and right edges
  meet without a seam, and the top and bottom rows are a single colour.
- The lower half is a plain, dark ground/haze gradient, so you can put your
  own terrain or water in front of it.
- These are 8-bit sRGB images (not HDR). They work as a visible background and
  for soft ambient light; for strong sun light, add your own directional light
  pointing from the sun position you see in the image.

HOW TO USE (one line per engine)
- Godot 4: WorldEnvironment > Environment > Background = Sky, Sky > Sky Material = new PanoramaSkyMaterial, Panorama = the PNG.
- Unity: Import the PNG (Texture Shape 2D, Wrap Mode Clamp is fine), create a Material with shader Skybox/Panoramic (Mapping Latitude Longitude Layout, Image Type 360 Degrees), assign it in Window > Rendering > Lighting > Environment > Skybox Material.
- Blender: World > Surface > Color: add an Environment Texture node, open the PNG, projection Equirectangular.

TIPS
- Use 2048x1024 for mobile or web, 4096x2048 for desktop.
- If you see a soft seam in your engine, turn off mipmaps or set the texture's
  horizontal wrap to Repeat; the image itself wraps cleanly.

LICENSE
CC0 1.0 (public domain dedication). Use anywhere, including commercial
projects, no credit required. See LICENSE.txt.
If you want to credit: "Skies: Soft Skies by Sheetwise Studio (CC0)".
