// Logical paper: x = -320..320, y = 0..760. Only text is painted on screen.
function createPoppy(canvas) {
  const ctx = canvas.getContext('2d', { alpha: false });
  const sin = Math.sin, cos = Math.cos, tau = Math.PI * 2;
  const clamp = x => Math.max(0, Math.min(1, x));
  function smooth(x) {
    x = clamp(x);
    return x * x * (3 - 2 * x);
  }
  let seed = 875;
  function random() {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 4294967296;
  }

  // Sample a relief at fixed typewriter intervals. Later layers occlude earlier ones.
  const cells = new Map();
  const ink = " .,:;i!+x%&$#@";
  function put(x, y, light, red = false, symbol = '') {
    const key = y * 1000 + x;
    const value = clamp(light + (random() - .5) * .13);
    const glyph = symbol || ink[Math.round(value * (ink.length - 1))];
    if (glyph === ' ') cells.delete(key);
    else cells.set(key, { x, y, red, glyph, value });
  }

  function container(x, y) {
    const u = x / 134;
    const a = Math.abs(u);
    const front = Math.sqrt(Math.max(0, 1 - u*u));
    const h = y - 554;
    // Foot, taper and overhanging lip of a turned pot.
    const t = (h - front * 19) / 160;
    const w = 115 - 34*t;
    const side = x / w;
    if (Math.abs(side) < 1 && t > 0 && t < 1) {
      let shade = .19 + .59 * Math.exp(-3.1 * (side + .45)**2);
      shade += .115 * sin(34 * Math.asin(side)) + .07 * cos(side * 53);
      if (t < .34) shade *= .36;
      if (t > .91) shade *= .48;
      if (t > .96 || Math.abs(side) > .97) shade = .83;
      put(x, y, shade);
    }
    if (a > 1) return;
    const edge = h - front * 25;
    if (edge >= 0 && edge < 40) {
      let light = .26 + .55 * Math.exp(-2.4*(u + .4)**2);
      if (edge < 6 || edge > 33) light = .96;
      if (edge > 26 && edge < 33) light *= .46;
      put(x, y, light);
    } else if (Math.abs(h) <= front*25) {
      const r = Math.hypot(u, h/25);
      put(x, y, r > .79 ? .97 : .05 + random() * .24);
    }
  }

  // A leaf is a bent blade with two differently lit faces and branching veins.
  function leaf(x, y, root, start, length, rise, bend, width) {
    const t = (x-root)/length;
    if (t <= 0 || t >= 1) return;
    const arch = sin(Math.PI*t);
    const mid = start - t*rise - bend*arch;
    const v = (y-mid) / (width * arch**.84);
    const d = Math.abs(v);
    if (d > 1 + .065*sin(t*44)) return;
    const vein = t*9 - d*.92;
    let light = (v < 0 ? .68 : .32) + .12*cos(vein*tau) - d*.18;
    if (Math.abs(vein - Math.round(vein)) < .09) light += .2;
    if (d > .89) light = .58;
    if (Math.abs(y-mid) < 3.7) light = .99;
    put(x, y, light);
  }

  const centerX = -21, centerY = 174;
  function stem(y) {
    return centerX + (y-centerY)*.055 + 29*sin((y-centerY)*.016);
  }
  for (let y = 4; y <= 752; y += 8) {
    for (let x = -305; x <= 305; x += 5) {
      const ground = Math.hypot(x/181,(y-729)/19);
      if (ground < 1) put(x, y, .25 * (1-ground) + .07);
      container(x,y);
      const shaft = x-stem(y);
      if (y >= centerY && y <= 564 && Math.abs(shaft) <= 8) {
        put(x,y, .62-shaft*.049, false, shaft < -2 ? '|' : '');
      }
      leaf(x,y,stem(478),478,-204,99,62,40);
      leaf(x,y,stem(418),418,204,134,27,37);
      leaf(x,y,stem(514),514,142,46,41,23);
    }
  }

  // Overlapping fans of crinkled tissue, from the back petals to the near edge.
  function petal(angle, length, spread, asymmetry, phase) {
    for (let y = 4; y < 344; y += 8) {
      for (let x = -265; x <= 240; x += 5) {
        const dx = x-centerX, dy = (y-centerY + .14*dx)/.73;
        const along = dx*cos(angle) + dy*sin(angle);
        const across = dy*cos(angle) - dx*sin(angle);
        if (along <= 0) continue;
        const r = Math.hypot(along,across);
        const theta = Math.atan2(across, along);
        const a = (theta + .12*sin(r/57+phase)) / spread;
        if (Math.abs(a) > 1) continue;
        const fold = a*13 + phase + 1.6*sin(r/82 + a*4);
        const rim = 1 + .056*sin(fold) + .022*sin(a*37+phase) + .035*cos(a*8);
        const radius = length * (1+asymmetry*a) * (1-a**4)**.42 * rim;
        if (r > radius) continue;
        const t = r/radius;
        let value = .26 + t*.57 + .12*sin(fold) + .085*cos(fold*2.8);
        value += .10*sin(44*a+phase+r*.012) - .27*a + .085*cos(5*a+phase);
        value *= .28 + .72*smooth((r-33)/73);
        value *= 1-.83*smooth((Math.abs(a)-.52)*2.25);
        if (radius - r < 6) value = .99 - .55*Math.abs(a)**3;
        else if (radius - r < 15) value *= .58;
        put(x, y, value, true);
      }
    }
  }
  petal(-1.53, 197, .94, -.04, 3);
  petal(-2.56, 202, .84, .08, 5);
  petal(-.48, 210, .89, .13, 7);
  petal(2.82, 187, .77, -.14, 2);
  petal(.48, 199, .78, -.07, 4);
  petal(1.62, 185, .82, .19, 1);

  for (let y = 108; y <= 244; y += 8) {
    for (let x = -95; x < 55; x += 5) {
      const dx = x-centerX, dy = (y-centerY + dx*.14)/.72;
      const r = Math.hypot(dx,dy);
      const angle = Math.atan2(dy, dx);
      const stamens = 56 + 9*cos(17*angle) + random()*7;
      if (r > stamens) continue;
      if (r < 23) put(x,y,.54+.31*cos(8*angle)+.12*sin(r));
      else if (r > stamens-9) put(x,y,.72,random() < .58,'*');
      else put(x,y,random()*.18);
    }
  }

  // Store a reversible flight for each glyph. Timelines and pointer input never
  // mutate the source layout, so a complete loop cannot accumulate drift.
  const points = Array.from(cells.values());
  for (const p of points) {
    p.depth = random();
    p.phase = random()*tau;
    p.distance = .21 + Math.sqrt(random())*.79;
    p.angle = Math.atan2(p.y-371,p.x) + (random()-.5)*3.8;
    p.lag = random()*.11;
    p.twist = (random()-.5)*2;
    p.sway = clamp((551-p.y)/400);
    p.ember = p.red && random() < .44;
  }

  // Cache the glyphs once, rather than rasterizing thousands of strings per frame.
  const atlas = document.createElement('canvas');
  const symbols = ink + '|*';
  const tile = 32;
  atlas.width = symbols.length * tile;
  atlas.height = 20 * tile;
  const pen = atlas.getContext('2d');
  pen.font = 'bold 26px "Courier New",monospace';
  pen.textAlign = 'center';
  pen.textBaseline = 'middle';
  for (let row = 0; row < 20; row++) {
    const light = row % 10;
    const grey = 89 + 18*light;
    pen.fillStyle = row < 10 ? 'rgb('+[grey,grey,grey]+')' : 'rgb('+[114+19*light,3+5*light,7+4*light]+')';
    for (let i = 0; i < symbols.length; i++) {
      pen.fillText(symbols[i], (i+.5)*tile, (row+.54)*tile);
    }
  }
  for (const p of points) {
    p.u = tile * symbols.indexOf(p.glyph);
    p.v = tile * Math.round(p.value*9);
  }
  let width, height, scale, ratio;
  function resize(maxFlowerWidth = Infinity) {
    width = canvas.clientWidth;
    height = canvas.clientHeight;
    ratio = Math.min(2, window.devicePixelRatio || 1);
    canvas.width = Math.round(width*ratio);
    canvas.height = Math.round(height*ratio);
    scale = Math.min(Math.min(width,maxFlowerWidth)/530, height/801);
  }

  function draw(time, pointer, swayTime = time) {
    ctx.setTransform(ratio,0,0,ratio,0,0);
    ctx.fillStyle = '#080808';
    ctx.fillRect(0,0,width,height);
    if (!scale) return;
    const beat = swayTime*tau/10;
    const jitter = smooth((time-3)/.98)*(1-smooth((time-4)/.24));
    const wind = sin(beat*2)*7 + sin(beat*3)*2;
    const size = 11.5 * scale;
    const compact = width < height;
    for (const p of points) {
      const progress = clamp(Math.min((time-4-p.lag)/1.12,(8-p.lag-time)/1.95));
      const fly = 1-(1-progress)**3;
      const angle = p.angle + fly*p.twist*.48 + fly*.07*sin(time*2+p.phase);
      const depth = .6 + p.depth*.54;
      const drift = p.distance * (depth*.55+.45) * fly;
      const jitterX = jitter * 4 * sin(96*time+p.phase);
      let x = width/2 + (p.x + wind*p.sway + jitterX)*scale;
      let y = height/2 + (p.y-380 + (p.x*.018*sin(beat*2)+2*sin(beat*3))*p.sway)*scale;
      x += cos(angle)*drift*width*.55 - p.x*scale*fly*(compact ? .85 : .52);
      y += sin(angle)*drift*height*.47 - (p.y-380)*scale*fly*.83;
      y += drift*height*.056*sin(time*1.8+p.phase);
      if (x < 0 || y < 0 || x > width || y > height) continue;
      if (pointer && !fly) {
        const dx = x-pointer.x, dy = y-pointer.y;
        const d = Math.hypot(dx,dy);
        const push = 1.7 * pointer.strength * clamp(1-d/(80*scale))**2;
        x += dx*push;
        y += dy*push;
      }
      const s = size*(1+fly*(depth-.74));
      const red = p.red && (p.ember || fly < .15 + p.depth*.48);
      const v = p.v + (red ? 10*tile : 0);
      ctx.drawImage(atlas,p.u,v,tile,tile,x-s/2,y-s/2,s,s);
    }
  }
  return { resize, draw };
}

// The standalone study uses a classic script; the Svelte page imports this module.
if (typeof window !== 'undefined') window.createPoppy = createPoppy;
