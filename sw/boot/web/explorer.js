'use strict';

// One worker input may trigger two entire frames of software multiplication.
const MANDEL_STEPS = 2000000000;
const VIEWS = {
    full:  [-2048, 0, 12288, 64, 16384],
    north: [-512, 3160, 2048, 40, 16384],
    coast: [-3000, 1280, 1700, 48, 16384],
    west:  [-5420, 0, 3072, 48, 16384]
};

// Match object-fit: contain. Ignore the bars and invert the screen Y axis.
function viewPoint(rect, clientX, clientY) {
    const scale = Math.min(rect.width/256, rect.height/160);
    if (!scale) return null;
    const x = (clientX - rect.left - rect.width/2)/(256*scale);
    const y = (rect.top + rect.height/2 - clientY)/(160*scale);
    return Math.abs(x) <= .5 && Math.abs(y) <= .5 ? {x,y} : null;
}

function changeView([cx,cy,width,iterations,escape], point, factor, recenter=false) {
    const clamp = (n,min,max) => Math.max(min,Math.min(max,Math.round(n)));
    const next = clamp(width*factor,1024,16384);
    // Preserve the coordinate under the cursor unless explicitly centering it.
    const dx = width - (recenter ? 0 : next);
    const dy = Math.floor(width*160/256) - (recenter ? 0 : Math.floor(next*160/256));
    return [clamp(cx+point.x*dx,-8192,8192),clamp(cy+point.y*dy,-8192,8192),
        next,iterations,escape];
}
