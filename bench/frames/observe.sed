/^pub struct Hc {$/a\
    frames_probe: FrameProbe = FrameProbe {},
/^fn Hc.clear(mut h: Hc) {$/a\
    h.frames_probe.previous.clear()\
    h.frames_probe.pool.clear()
s/^fn Hc.load(mut h: Hc,/fn Hc.load_packed(mut h: Hc,/
/^fn Hc.eval_app(mut h: Hc,/a\
    if h.frames_probe.scalar {\
        h.frames_probe.scalar_apps += 1\
        return h.eval_long_app(env, env.base_exprs[expr_index(e.to_u64())], fr)?\
    }
s/^    h.small_spine(h0, buf, narg, hc_done(hash))$/    let before = h.nodes.len()\
    let value = h.small_spine(h0, buf, narg, hc_done(hash))\
    if h.frames_probe.active { h.observe_app(env, e, fr, h0, buf, narg, value, before) }\
    value/
/^fn Hc.eval_long_app(mut h: Hc,/,/^}$/ {
    s/let index = n.arg/let index = if h.frames_probe.scalar { 0u8 } else { n.arg }/
    s/index = env.base_exprs\[c\].arg/index = if h.frames_probe.scalar { 0u8 } else { env.base_exprs[c].arg }/
}
