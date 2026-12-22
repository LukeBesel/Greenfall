P = load(who)
LUMI = who == "lumi"
mid_z = 0.70 if LUMI else 0.0
if view in ("front", "side", "back"):
    world([(0.0, (0.18, 0.18, 0.18)), (1.0, (0.18, 0.18, 0.18))], 1.0)
    d = {"front": (0, 1), "side": (1, 0), "back": (0, -1)}[view]
    dist = 6.3 if LUMI else 1.72
    camera((d[0] * dist, d[1] * dist, mid_z + 0.06 * dist * 0.4), (0, 0, mid_z), lens=85 if LUMI else 90)
    k = 1.0 if LUMI else 0.075
    r = Vector((d[1], -d[0], 0)); f = Vector((d[0], d[1], 0)); s_ = 1 if LUMI else 0.3
    light('AREA', (f * 2.2 - r * 2.0) * s_ + Vector((0, 0, mid_z + 2.2 * s_)), (0, 0, mid_z), 170 * k, (1, 0.97, 0.93), 1.6 * s_)
    light('AREA', (f * 1.6 + r * 2.6) * s_ + Vector((0, 0, mid_z + 0.6 * s_)), (0, 0, mid_z), 55 * k, (0.9, 0.95, 1), 2.2 * s_)
    light('AREA', (-f * 2.4 + r * 1.0) * s_ + Vector((0, 0, mid_z + 2.0 * s_)), (0, 0, mid_z), 130 * k, (1, 1, 1), 1.2 * s_)
elif view == "hero":
    sunset()
    ground(1.1, 0.07)
    kerb()
    street()
    props([("Television_01", -1.45, -0.55, 0, 0, 205), ("cardboard_box_01", -2.1, -1.5, 0, 0, 20), ("plastic_crate_01", 1.25, -1.6, 0, 0, 30), ("old_tyre", 1.9, -0.9, 0, 0, 10),
           ("can_rusted", -0.62, 0.62, 0, 90, 40), ("trashbag", -2.9, -0.6, 0, 0, 70), ("plastic_jerrycan", 0.95, -0.85, 0, 90, 60), ("metal_trash_can", 2.9, -2.6, 0, 0, 0), ("cement_bag", -0.7, -2.3, 0, 0, 80), ("boombox", 0.2, -2.0, 0, 0, 190)])
    if LUMI:
        rot(P["head"], x=-3, y=5, z=9)
        # one hand raised, palm up, the other loose
        rot(P["arm_upper_l"], x=10, y=-22)
        rot(P["arm_fore_l"], x=62, y=10, z=-20)
        rot(P["hand_l"], x=14)
        rot(P["arm_upper_r"], x=-10, y=6)
        camera((1.50, 3.10, 1.05), (0.03, 0.0, 0.76), lens=46, fstop=2.2, focus=(0.08, 0.28, 0.9))
        light('SUN', (-4.5, -4.0, 2.2), (0, 0, 0.7), 5.5, (1.0, 0.62, 0.34), 0.03)
        light('AREA', (3.0, 3.2, 2.6), (0, 0, 0.8), 85, (0.80, 0.88, 1.0), 2.5)
        light('AREA', (-2.0, 3.4, 1.0), (0, 0, 0.8), 28, (1.0, 0.80, 0.62), 2.0)
        glow((0, 0, 0.07), 1.6)
    else:
        for o in [o for o in P.values() if o.parent is None]:
            o.matrix_world = Matrix.Translation((0, 0, 1.0)) @ Euler((math.radians(-4), math.radians(7), math.radians(6))).to_matrix().to_4x4() @ o.matrix_world
        camera((0.46, 1.13, 1.09), (0.0, 0.0, 0.972), lens=56, fstop=4.0, focus=(0.03, 0.15, 1.0))
        light('SUN', (-4.5, -4.0, 2.4), (0, 0, 0.7), 5.5, (1.0, 0.62, 0.34), 0.03)
        light('AREA', (1.0, 1.1, 1.9), (0, 0, 1.0), 8, (0.80, 0.88, 1.0), 0.8)
        light('AREA', (-0.8, 1.2, 1.1), (0, 0, 1.0), 2.6, (1.0, 0.80, 0.62), 0.7)
elif view == "game":
    # the play camera: vertical FOV 70, 8.6 m back, pitched down 0.34 rad, looking at his back
    sunset()
    ground(0.5, 0.03)
    props([("Television_01", -2.2, 1.0, 0, 0, 160), ("cardboard_box_01", -3.0, 0.2, 0, 0, 20), ("plastic_crate_01", 2.4, 0.9, 0, 0, 30), ("old_tyre", 3.1, 2.2, 0, 0, 10), ("can_rusted", 1.0, -1.2, 0, 90, 40),
           ("trashbag", -3.8, 1.5, 0, 0, 70), ("plastic_jerrycan", 1.7, -0.4, 0, 90, 60), ("metal_trash_can", 4.4, 0.6, 0, 0, 0), ("cement_bag", -1.6, 3.0, 0, 0, 80), ("boombox", 0.9, 3.4, 0, 0, 190)])
    if LUMI:
        t = Vector((0, 0, 0.75))
    else:
        for o in [o for o in P.values() if o.parent is None]:
            o.matrix_world = Matrix.Translation((0.67, 0.22, 1.61)) @ o.matrix_world
        load("lumi"); t = Vector((0, 0, 0.75))
    camera(t + Vector((0, -8.6 * math.cos(0.34), 8.6 * math.sin(0.34))), t, vfov=70)
    light('SUN', (-5.0, 3.0, 2.6), (0, 0, 0), 5.5, (1.0, 0.66, 0.40), 0.02)
    light('SUN', (3, -5, 6), (0, 0, 0), 0.7, (0.75, 0.85, 1.0), 0.6)
    glow((0, 0, 0.07), 1.6)
