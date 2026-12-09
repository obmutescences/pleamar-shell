//  The frame's glass as a disturbed surface.  It runs on the group that holds
//  the existing frame body, so the four monitor edges (and the open drawer's
//  rim when active) move as one continuous liquid-glass body with no extra
//  overlay geometry.
//
//  Driven by a gated `spin` clock in `s.a.z` (wrapped modulo 20*pi) instead of
//  built-in `s.time`, so speed changes never phase-jump and lock/DPMS-off
//  rests at 0 fps.  All temporal frequencies are multiples of 0.1 so the 20*pi
//  wrap is seamless.
//
//  s.a: bass (0..1), panel_rim (0..1), clock (rad mod 20*pi), panel_cy (px)
//  s.b: cut_or_panel_w (px), panel_h (px), edge_amp (px), rim_strength (0..2)

fn shade(s: Shader) -> vec4<f32> {
    let p = s.pos;
    let bass = clamp(s.a.x, 0.0, 1.0);
    let panel = clamp(s.a.y, 0.0, 1.0);
    let ts = s.a.z;
    let pc = vec2<f32>(s.size.x * 0.5, s.a.w);
    let pw = max(s.b.x, 0.0);
    let half = vec2<f32>(pw * 0.5, max(s.b.y, 0.0) * 0.5);
    let edge_amp = max(s.b.z, 0.0);
    let rim_k = clamp(s.b.w, 0.0, 2.0);

    //  Four-edge travelling liquid waves bending the existing glass frame ring.
    //  Decay width adapts gently to amplitude so tall crests stay smooth
    //  without warping the middle of the screen.
    let decay = max(40.0, edge_amp * 2.4);
    let wt_raw = exp(-p.y / decay);
    let wb = exp(-(s.size.y - p.y) / decay);
    let wl = exp(-p.x / decay);
    let wr = exp(-(s.size.x - p.x) / decay);

    //  When no drawer rim is active, soften the top wave behind the clock pill
    //  so the bar glass stays calm around the digits while flanking rails flow.
    var top_guard = 1.0;
    if (panel < 0.5 && pw > 1.0) {
        let notch_dist = abs(p.x - s.size.x * 0.5);
        top_guard = mix(0.22, 1.0, smoothstep(pw * 0.5 - 6.0, pw * 0.5 + 34.0, notch_dist));
    }
    let wt = wt_raw * top_guard;

    //  Clockwise multi-harmonic travelling wave along all four edges.
    //  Inward bias keeps the 8 px glass rail unbroken at wave troughs while
    //  allowing crests to undulate cleanly inward up to `edge_amp` px.
    let wave_t = 0.65 * sin(p.x * 0.0125 - ts * 2.0)
               + 0.35 * sin(p.x * 0.0053 + ts * 1.2 + 1.7);
    let wave_b = 0.65 * sin(p.x * 0.0125 + ts * 2.0 + 1.1)
               + 0.35 * sin(p.x * 0.0053 - ts * 1.2 + 3.4);
    let wave_l = 0.65 * sin(p.y * 0.0125 + ts * 2.0 + 2.0)
               + 0.35 * sin(p.y * 0.0053 - ts * 1.2 + 4.1);
    let wave_r = 0.65 * sin(p.y * 0.0125 - ts * 2.0 + 0.6)
               + 0.35 * sin(p.y * 0.0053 + ts * 1.2 + 2.9);

    let trough_lim = min(edge_amp * 0.32, 4.5);
    let swell_t = mix(-trough_lim, edge_amp, 0.5 + 0.5 * wave_t);
    let swell_b = mix(-trough_lim, edge_amp, 0.5 + 0.5 * wave_b);
    let swell_l = mix(-trough_lim, edge_amp, 0.5 + 0.5 * wave_l);
    let swell_r = mix(-trough_lim, edge_amp, 0.5 + 0.5 * wave_r);

    //  Top/left inward bulge samples smaller coords (-); bottom/right (+).
    let ay = -swell_t * wt + swell_b * wb;
    let ax = -swell_l * wl + swell_r * wr;

    //  The open drawer's rim: soft rounded-rectangle band moving with the
    //  same water during opening/wobble or music playback.
    var bx = 0.0;
    var by = 0.0;
    if (panel > 0.005 && rim_k > 0.001) {
        let d = abs(p - pc) - half;
        let sd = length(max(d, vec2<f32>(0.0, 0.0))) + min(max(d.x, d.y), 0.0);
        let rim = exp(-abs(sd) / 18.0) * panel;
        let amp = (2.5 + 4.5 * bass) * rim * rim_k;
        bx = amp * sin((p.x + p.y) * 0.035 - ts * 4.5);
        by = amp * cos((p.x - p.y) * 0.031 + ts * 3.8);
    }

    let q = clamp(
        vec2<f32>(p.x + ax + bx, p.y + ay + by),
        vec2<f32>(0.5, 0.5),
        s.size - vec2<f32>(0.5, 0.5)
    );
    return inside(s, q);
}
