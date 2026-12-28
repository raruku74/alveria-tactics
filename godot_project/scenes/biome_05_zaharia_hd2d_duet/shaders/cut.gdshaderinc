// 断面カット: a wall that stands in the way is sliced at height cut_y. Its shadow stays, because separate plain bodies throw it.
uniform float cut_y = 1000.0;                // metres; everything above is gone
uniform float gone = 0.0;                    // for cloth: 0 whole .. 1 folded away
uniform float close_by = 0.0;                // whatever comes this close to the camera (metres) fades out

bool cut_away(vec3 p, vec3 eye, float dither) {
	return p.y > cut_y || distance(p, eye) < close_by * (0.90 + 0.20 * dither);
}
