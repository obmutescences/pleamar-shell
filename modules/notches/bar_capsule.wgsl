//  Vertical liquid-fluid capsule gauge for top-bar CPU & Memory monitors.
//  Liquid fills from bottom to top with dual sloshing horizontal meniscus waves.
//
//  Does NOT read `s.time` directly: driven by a gated `spin` clock in `s.b.w`
//  (wrapped modulo 20*pi) so the scene can rest at 0 fps when locked, DPMS off,
//  hidden, or under reduced motion.  All wave angular frequencies are constant
//  multiples of 0.1 so level/hover changes never cause phase jumps (twitching)
//  and wrapping at 20*pi is seamless.
//
//  values:
//    s.a.x = level      (0..1 usage)
//    s.a.y = glass_mode (0 flat, 1 liquid glass)
//    s.a.z = phase      (radians offset so CPU & MEM slosh independently)
//    s.a.w = motion     (0 reduced motion, 1 live fluid)
//    s.b.x = hover      (0..1 pointer hover)
//    s.b.y = frost      (0..1 glass frost amount, 0 clear .. 1 frosted)
//    s.b.z = hi         (specular highlight strength, ~0.6..1.5)
//    s.b.w = clock      (gated seconds wrapped mod 62.83185307 = 20*pi)
//  colors:
//    s.color  = main fluid hue      (CPU: primary->alert, MEM: secondary->alert)
//    s.color2 = companion fluid hue (CPU: secondary,      MEM: primary)

fn sd_capsule(p: vec2<f32>, half_size: vec2<f32>, radius: f32) -> f32 {
    let q = abs(p) - (half_size - vec2<f32>(radius, radius));
    return length(max(q, vec2<f32>(0.0, 0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

//  Preserve vibrancy when blending two potentially complementary theme colours.
fn vivid_mix(a: vec3<f32>, b: vec3<f32>, t: f32) -> vec3<f32> {
    let lin = mix(a, b, t);
    let peak = max(max(lin.r, lin.g), lin.b);
    let goal = mix(max(max(a.r, a.g), a.b), max(max(b.r, b.g), b.b), t);
    let gain = clamp(goal / max(peak, 0.001), 1.0, 1.32);
    return clamp(lin * mix(1.0, gain, 0.65), vec3<f32>(0.0), vec3<f32>(1.0));
}

fn shade(s: Shader) -> vec4<f32> {
    let level = clamp(s.a.x, 0.0, 1.0);
    let glass_mode = clamp(s.a.y, 0.0, 1.0);
    let phase = s.a.z;
    let motion = clamp(s.a.w, 0.0, 1.0);
    let hover = clamp(s.b.x, 0.0, 1.0);
    let frost = clamp(s.b.y, 0.0, 1.0);
    let hi = clamp(s.b.z, 0.5, 1.5);
    let t = s.b.w * motion;

    let half_size = s.size * 0.5;
    let p = s.pos - half_size;
    let r = min(half_size.x, half_size.y);
    let d = sd_capsule(p, half_size, r);

    let aa = max(1.0 / max(s.scale, 1.0), 0.35);
    let outer_mask = clamp(0.5 - d / aa, 0.0, 1.0);
    if (outer_mask <= 0.001) {
        return vec4<f32>(0.0, 0.0, 0.0, 0.0);
    }

    let inset = mix(0.80, 1.05, glass_mode);
    let inner_mask = clamp(0.5 - (d + inset) / aa, 0.0, 1.0);

    //  Normalized coordinates inside the liquid cavity (iy: 0 top .. 1 bottom).
    let inner_w = max(s.size.x - inset * 2.0, 1.0);
    let inner_h = max(s.size.y - inset * 2.0, 1.0);
    let ix = clamp((s.pos.x - inset) / inner_w, 0.0, 1.0);
    let iy = clamp((s.pos.y - inset) / inner_h, 0.0, 1.0);

    //  Liquid height from bottom (0 empty .. 1 full).
    let fill = mix(0.11, 0.99, level);
    let surface_base = 1.0 - fill;
    let edge_damp = smoothstep(0.0, 0.06, level) * (1.0 - smoothstep(0.93, 1.0, level));

    //  Dual sloshing horizontal surface waves with constant angular frequencies
    //  (all multiples of 0.1 so wrapping at 20*pi is seamless and level changes
    //  never teleport phase).
    let w1 = sin(ix * 4.2 - t * 2.0 + phase) * 0.72
           + sin(ix * 7.6 + t * 2.6 + phase * 1.6) * 0.28;
    let w2 = sin(ix * 3.8 + t * 1.7 + phase + 2.2) * 0.70
           + cos(ix * 6.8 - t * 2.3 + phase * 0.85) * 0.30;

    let wall_x = abs(ix * 2.0 - 1.0);
    let cap_rise = wall_x * wall_x * 0.032 * edge_damp;
    let amp = (0.056 + 0.016 * level + 0.024 * hover) * (0.35 + 0.65 * edge_damp);

    //  Smaller y = higher liquid surface.
    let front_y = clamp(surface_base + w1 * amp - cap_rise, -0.05, 0.98);
    let back_y  = clamp(surface_base - 0.050 * edge_damp + w2 * (amp * 1.22) - cap_rise * 0.55, -0.08, 0.98);

    let wy_aa = max(1.1 / max(inner_h * s.scale, 1.0), 0.022);
    let m_front = smoothstep(front_y - wy_aa, front_y + wy_aa, iy) * inner_mask;
    let m_back  = smoothstep(back_y - wy_aa * 1.25, back_y + wy_aa * 1.25, iy) * inner_mask;

    //  Internal rising fluid currents blending primary & companion hues.
    let rise_pos = 1.0 - iy;
    let f1 = 0.5 + 0.5 * sin(rise_pos * 7.5 - t * 2.1 + ix * 3.2 + phase);
    let f2 = 0.5 + 0.5 * sin(rise_pos * 12.5 - t * 3.1 - ix * 4.4 + phase * 1.3);
    let flow = f1 * 0.65 + f2 * 0.35;
    let prog = clamp(rise_pos / max(fill, 0.14), 0.0, 1.0);

    let c_main = s.color.rgb;
    let c_comp = s.color2.rgb;
    let c_front = vivid_mix(c_main, c_comp, (0.04 + 0.16 * flow) * (0.28 + 0.72 * prog));
    let c_back  = vivid_mix(c_main, c_comp, 0.28 + 0.14 * f1);

    //  Premultiplied Porter-Duff compositing to prevent edge fringes.
    var dst_rgb = vec3<f32>(0.0, 0.0, 0.0);
    var dst_a = 0.0;

    if (glass_mode < 0.5) {
        //  ── Flat Style ─────────────────────────────────────────────────
        //  1. Clean recessed neutral capsule track
        let trk_rgb = vec3<f32>(0.05, 0.07, 0.09);
        let trk_a = 0.36;
        dst_rgb = trk_rgb * trk_a;
        dst_a = trk_a;

        //  2. Translucent back fluid wave (companion-accented)
        let ba = 0.48 * m_back;
        dst_rgb = c_back * ba + dst_rgb * (1.0 - ba);
        dst_a = ba + dst_a * (1.0 - ba);

        //  3. Crisp matte front fluid body with subtle bottom-to-top tonal flow
        let flat_liq = clamp(mix(c_front * 0.91, c_front * 1.08, 0.25 + 0.75 * prog), vec3<f32>(0.0), vec3<f32>(1.0));
        let fa = 0.95 * m_front;
        dst_rgb = flat_liq * fa + dst_rgb * (1.0 - fa);
        dst_a = fa + dst_a * (1.0 - fa);

        //  4. Crisp thin flat capsule outline
        let rim_w = 0.45 + aa * 0.5;
        let rim = clamp(1.0 - abs(d + 0.45) / rim_w, 0.0, 1.0);
        let rim_col = mix(vec3<f32>(0.88, 0.92, 0.96), c_main, 0.26);
        let ra = rim * (0.18 + 0.14 * hover);
        dst_rgb = rim_col * ra + dst_rgb * (1.0 - ra);
        dst_a = ra + dst_a * (1.0 - ra);
    } else {
        //  ── Liquid Glass Style ─────────────────────────────────────────
        //  1. Subtle smoked-crystal vial interior
        let cav_rgb = mix(vec3<f32>(0.03, 0.05, 0.08), c_main, 0.08);
        let cav_a = 0.24 + 0.08 * frost;
        dst_rgb = cav_rgb * cav_a;
        dst_a = cav_a;

        //  2. Translucent glowing back wave inside the glass vial
        let ba = 0.50 * m_back;
        dst_rgb = c_back * ba + dst_rgb * (1.0 - ba);
        dst_a = ba + dst_a * (1.0 - ba);

        //  3. Saturated jewel-toned cylindrical liquid with internal caustics
        let caustic = pow(flow, 2.2) * 0.28;
        let side_lift = (1.0 - ix) * 0.24;
        let glass_liq = mix(c_front * 0.82, mix(c_front, vec3<f32>(1.0), 0.22), clamp(side_lift + caustic, 0.0, 1.0));
        let fa = (0.84 + 0.10 * ix) * m_front;
        dst_rgb = glass_liq * fa + dst_rgb * (1.0 - fa);
        dst_a = fa + dst_a * (1.0 - fa);

        //  4. Crisp refracted meniscus gleam along the sloshing liquid surface
        let men = exp(-abs(iy - front_y) / 0.038) * edge_damp * inner_mask;
        let men_col = mix(c_main, vec3<f32>(1.0), 0.74);
        let ma = men * (0.60 + 0.18 * hover);
        dst_rgb = men_col * ma + dst_rgb * (1.0 - ma);
        dst_a = ma + dst_a * (1.0 - ma);

        //  5. Soft internal caustic bounce along the lower-right curve of the liquid
        let bounce = smoothstep(0.58, 0.88, ix) * (1.0 - smoothstep(0.88, 1.0, ix)) * m_front;
        let b_col = mix(c_main, vec3<f32>(1.0), 0.36);
        let boa = bounce * 0.26;
        dst_rgb = b_col * boa + dst_rgb * (1.0 - boa);
        dst_a = boa + dst_a * (1.0 - boa);

        //  6. Sleek curved vertical glass specular highlight along the left tube wall
        let end_fade = smoothstep(0.08, 0.24, s.uv.y) * (1.0 - smoothstep(0.76, 0.92, s.uv.y));
        let spec_w = mix(0.09, 0.18, frost);
        let spec_x = exp(-pow((ix - 0.20) / spec_w, 2.0));
        let sa = clamp(spec_x * end_fade * inner_mask * mix(0.42, 0.18, frost) * hi, 0.0, 0.56);
        dst_rgb = vec3<f32>(1.0) * sa + dst_rgb * (1.0 - sa);
        dst_a = sa + dst_a * (1.0 - sa);

        //  7. Directional Fresnel glass tube rim (bright top-left catch-light, tinted lower-right rim)
        let rim_w = 0.52 + aa * 0.50;
        let rim = clamp(1.0 - abs(d + 0.52) / rim_w, 0.0, 1.0);
        let nx = p.x / max(half_size.x, 1.0);
        let ny = p.y / max(half_size.y, 1.0);
        let light_dir = ny * 0.65 + nx * 0.35;
        let rim_col = mix(vec3<f32>(1.0), mix(c_main, vec3<f32>(1.0), 0.38), smoothstep(-0.25, 0.85, light_dir));
        let ra = rim * mix(0.56, 0.26, smoothstep(-0.75, 0.75, light_dir)) * (0.85 + 0.25 * hover);
        dst_rgb = rim_col * ra + dst_rgb * (1.0 - ra);
        dst_a = ra + dst_a * (1.0 - ra);
    }

    let final_a = clamp(dst_a * outer_mask, 0.0, 1.0);
    let final_rgb = dst_rgb / max(dst_a, 0.0001);
    return vec4<f32>(final_rgb, final_a);
}
