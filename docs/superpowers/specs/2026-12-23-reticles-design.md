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
