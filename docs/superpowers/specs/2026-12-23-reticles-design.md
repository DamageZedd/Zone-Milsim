# Reticles that match the dials and look like the real ones

The user, 2026-12-23: "Make the reticle marks match the dials"; "do not edit any other mod except ours. So if we need to
make our own reticle for scopes, then we do."; "The scope details ... are far too small to actually be readable. The scope
should look like a real scope. All scopes need their own design based on their real-life counterparts, so please do some
research".

How it works: `zm_f05_reticle.script` wraps `z_3d_scopes.parse_parameters` at run time (nothing of 3DSS changed on disk), sets
our picture on the lens (`set_shader`) and sends our size. Lens sizes per weapon model: `zm_f05_lens_data.script`, made by
`assets/tools/find_lenses.py`. Which scope a gun has: the picture of the original reticle on its lens. Size:
LENS_K 4.5 * span in mil * UI units per mil / (lens width on screen * widest zoom / zoom). Pictures: `tools/make_reticle.py`,
own drawings, white with the lines in the alpha channel, DXT5; the mark switch of 3DSS colours them.
Test guns: `wpn_sv98`, `wpn_k98_mod`, `wpn_dvl10_ado`, `wpn_dvl10_cortex`. Always wheel the scope up to 10x in the game.

Original pictures on scopes with dials (guns using it): acog_lum_centered 110, leupold_cross 81, pn23 43, tac30 37,
march_fmc3 33, pso1m21 30, vortex 27, 1p59 27, 1p78 26, shorty 25, posp6x 23, pso1 22, cortex 21, monstrum 20, hamr 11,
1pn93t 10, march_unic(_new) 10, susat_lum 6, bravo4 5, diavari 4, trihawk 4, march_fml1 4, pu 2, elcan 2, dedal 2, and one
each of acog_ta47c_9mm, monstrum_2x32_mark, po4, scout_sb_3-20x.

The user, 2026-12-23 (later): "Remember, everything is a simulation here, so they need to be exactly like their real-life
counterparts." So: every picture follows the maker's published drawing and subtensions, true to scale against the dials. A
scope whose real reticle has no mil marks (ACOG, PU) gets none. A dimension we could not find a source for is marked as an
estimate in the table of sources, never passed off as the real one.

## Real reticles: sources and figures

| Game scope (original picture) | Real reticle | Figures | Source |
|---|---|---|---|
| Burris TAC30 (tac30) | Ballistic CQ | mil: ring 7 inside 9 outside; dot .66; dots below at 1.0 (.33), 1.8 (.25), 2.8 (.2), 3.9 (.55, open in the ring); side bars from 1 to 2.5 with ends .75 high, bar .2; upper bar the same; 100 yd zero | burrisoptics.com/reticles/ballistic-cq |
| March-F 1-8 Shorty (shorty) | FMC-3 | mil: dot .2; ring 6 wide, line .25; cross line .15; marks each 1 mil, .75 long, 2 long at each 5 (numbered) and 1.5 in between low down; to 9 left, right and up, 19 down; posts from 10 (20 down), .5 at the tip, tapering wider | marchscopes.com FMC-3 detail |
| March-F 3-24x52 (march_fmc3), K98 (march_fml1) | FML-1 | mil: dot .1; line .07; marks each .5 (.25 long) and 1 (.5 long), 1 long at 5, 10; numbers each 2; to 4 left, right and up, 15 down; gap 1, then 1 mil of .2 marks, then posts .5 at the tip | marchscopes.com A06_FML-1 |
| Mark 4 HAMR (hamr) | CM-R2 | ring 5.0/6.1 MOA (1.5/1.75 mil) open below; post from 3.0 MOA; lines at 6.5, 11, 17, 24, 33 MOA wide 4.3, 3.4, 2.9, 2.5, 2.2 (4..8 numbered at 4, 6, 8) | leupold.com Illum_CM-R2.pdf |
| 1P59/1P69 Giperon (1p59) | own | row of 1-mil marks to 10 each side, numbered 5 and 10, long lines outside, chevron in the middle, three more below with "12" at the middle one; broken range lines above; range ring 1-10 at the edge that turns with the zoom | photos through a 1P59, poster of the SV-98 sight |
| ACOG 4x32 (acog_lum_centered, acog_lum) | RCO A4 chevron | MOA from the tip: chevron 4.6 high, line 1.2, 5.53 wide; lines at 7.6 (4.2 wide), 11.6 (3.3), 16.7 (2.8), 23.4 (2.4), 31.9 (2.1), "4" and "6" beside; horizontal scale from 10 mil to 54 mil each side, line .45, marks each 5 mil (6.9 high) and 10 mil (13.8 high); 100 m zero at the tip | trijicon.com RCO_A4_Chevron_Reticle_Dimensions4x32.pdf |
| Mark 8 CQBSS (leupold_cross) | M-TMR | mil: open middle .5; marks each .5 (.25 long) and 1 (.5 long) to 2.5; .5 line from 2.5 to 17 (red to the maker's 8x circle), marks each 1 (2 long), numbers each 2; heavy 2.0 line outside; range brackets 7-12 below; fine line .10 (American Rifleman; the sheet prints .01) | leupold.com FFP_Illum_M-TMR_110456.pdf |
| Razor HD Gen II 1-6 (vortex) | JM-1 BDC | MOA: marks at 2.4, 5.6, 9.5, 14.6 (300-600 yd), thin cross, heavy side bars from about 14.5, heavy end at the bottom; 200 yd zero | Vortex JM-1 manual |
| Mark 3/4 fixed and hunting scopes | TMR | mil: fine .04, marks each .5 (.3) and 1 (.4) to 5, heavy .12 beyond, mark at 10 | leupold.com TMR_Reticle_Spec_Sheet.pdf |
| Trihawk 3x30 (trihawk) | Trident MOA | MOA: ring about 44 across open at top, sides and bottom; trident tip in the middle; marks each 4 below | Swampfox Trihawk reticle guide |
| 1P78 Kashtan (1p78) | own | mil: chevron with a dot below its tip for 500 m; chevrons for 600 and 700 m ("7"); vertical marks at 2.5, 5, 7.5, 10 each side, 2.1, 2.4, 2.9, 3.6 high, hanging from the line through the tip; "4" at the right; long side lines from about 12 to 18; post below 7.2 high; 400 m zero | maker's manual drawing and photo, russianoptics.net/1P78Kashtan.html |
| PSO-1 (pso1), POSP (posp6x) | PSO-1 | mil: marks each 1 to 10 left and right (1 long, 2 at 5 and 10), lines from 12 to 32; chevrons at 0 (1.2 wide), 3.36, 7.22, 11.44 (.55 wide, .9 high); 1.7 m range curve lower left, base line 19.9 below, 31.8 to 5.3 left, curve heights 2:17.8 left.. as drawn; "10" at both ends, "1,7" below | Wikimedia PSO1-reticle.svg (47.9 units = 1 mil), read as measurements |
| Razor HD Gen II 1-6, more | JM-1 | mark widths 2.865, 2.15, 1.7, 1.435; line .5; side bars from 15, 1.5 thick; bottom post from 35; dot .5 (all MOA) | Vortex JM-1 manual, page 5 |

Real magnification: the game's "10x" is a view 9.05 degrees high, about 7.3x by the size of things on the screen (view without a scope: 60
degrees). `SetScopeZoomFactor` and `SetMinScopeZoomFactor` exist, so the real figure (1P59 3-10x, March-F 3-24x, ACOG 4x ...) can be set.
View height for M times: 2 atan(tan(30 deg) / M); engine value = that / 0.75.

## State

Done, 558 of the 607 gun models with dials. Second round:

| Game scope (original picture) | Real reticle | Source |
|---|---|---|
| PSO-1M2-1 (pso1m21) | its own, for the VSS and AS, range curve to 400 m | photo through a real one, line-f.ru; 12.65 pixels a mil; the curve fits 1.7 m to 4 % |
| Razor HD Gen III 1-10 (cortex) | EBR-9 MRAD | Vortex EBR-9 MRAD reticle manual, pages 4 to 7 |
| PN-23 (pn23) | PN23-5 with the maker's mil-dot option, 5x | NPZ news and shops name the option; figures of the standard mil-dot from Leupold's sheet |
| M24, M98B (diavari) | Mark 4 3.5-10x with TMR, second focal plane | Leupold TMR sheet; which scope the model shows is our choice |
| PU (pu) | posts 2 mil, gap 7 mil | Kalinka Optics PU guide |
| Trihawk (trihawk) | Trident MOA | Swampfox reticle guide, read from a small picture |
| Monstrum 2x32 (monstrum) | circle dot, 2 MOA and 60 MOA | Monstrum support names the type for the 2x32; figures of their 3x |
| SUSAT (susat_lum) | the pointer | shape from the user manual; widths estimated |

Measured against holes at logged angles, marks against the view: 1P59 +0.3 %, ACOG 0.1, M-TMR 0.8, CM-R2 -0.9, PN-23 -0.7, PSO-1M2-1 -1.3,
M24 -1.6, FMC-3 -1.8, EBR-9 -2.1, PSO-1 and 1P78 -2 to -2.5, Ballistic CQ -3.4. Not measured: FML-1, JM-1, PU, Trihawk, Monstrum, SUSAT, POSP.

Electric sights (1PN93, Echo1 and other thermals) are dark without a battery: in tests put one in first, `batteries_dead` with cond 1 dropped on
the gun through `ActorMenu_on_item_drag_drop`. The user, 2026-12-23: "Scopes that are electric need a battery in them for in-game testing".

Left as they are, with nothing to mismatch: magnifiers without a reticle (14), 1PN93 (10, chevron and bars, no mil scale), the plain cross of the
Remington 700 and TRG (10). Left without a source: BRAVO4 (5; not in SIG's reticle sheets), SpecterDR (2), K98 with a thermal clip-on (2), Dedal (2),
PO4x34, ACOG 9 mm, Steyr Scout's Schmidt & Bender.
Estimates: 1P59 chevrons use the PSO-1's drops; the POSP 6x24 uses the PSO-1 picture; line widths of the Russian ones by eye from photos.
Limits: at the lowest zoom of the March and the Mark 8 the outer posts end before the rim (the picture is not wide enough).
