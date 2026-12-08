// signed distance to the island's outline: negative inside. Corners are superellipses, close to the kit's
// G2 clothoid. attached = grows from the top edge (no top side), with the two concave flares.
float corner(vec2 q, float R) {          // q = offset past the corner's centre, outwards positive
    vec2 m = max(q, 0.0);
    float l = pow(pow(m.x, 2.7) + pow(m.y, 2.7) + 1e-6, 1.0 / 2.7);
    return l + min(max(q.x, q.y), 0.0) - R;
}
float islandSdf(vec2 p, vec4 box, vec4 rad, float flare, float closed) {     // rad = tl, tr, br, bl
    vec2 c = 0.5 * (box.xy + box.zw), half_ = 0.5 * (box.zw - box.xy), v = p - c;
    float r = v.x < 0.0 ? (v.y < 0.0 ? rad.x : rad.w) : (v.y < 0.0 ? rad.y : rad.z);
    if (closed < 0.5 && v.y < 0.0) r = 0.0;
    float R = min(r * 1.29, min(half_.x, half_.y));
    vec2 q = abs(v) - half_ + R;
    if (closed < 0.5) q.y = v.y - half_.y + R;                                // no top side
    float d = corner(q, R);
    // in the flare band the side IS the concave quarter circle (no straight edge behind it)
    if (closed < 0.5 && flare > 0.5 && p.y >= box.y && p.y <= box.y + flare) {
        if (v.x < 0.0 && p.x >= box.x - flare)
            d = flare - distance(p, vec2(box.x - flare, box.y + flare));
        else if (v.x > 0.0 && p.x <= box.z + flare)
            d = flare - distance(p, vec2(box.z + flare, box.y + flare));
    }
    return d;
}
