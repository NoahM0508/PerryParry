import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { PNG } from 'pngjs';

export function buildIcons(out) {
  const files = [];
  // Scale the title's first idle frame with nearest-neighbor sampling.
  const sprite = PNG.sync.read(readFileSync(new URL(
    '../assets/Perry/1 Pink_Monster/Pink_Monster_Idle_4.png', import.meta.url)));
  const icons = [180, 192, 512].map(size => {
    const icon = new PNG({ width: size, height: size });
    for (let y = 0; y < size; y++) {
      for (let x = 0; x < size; x++) {
        const sx = Math.floor(x * sprite.width / 4 / size);
        const sy = Math.floor(y * sprite.height / size);
        const from = (sy * sprite.width + sx) * 4;
        const to = (y * size + x) * 4;
        const alpha = sprite.data[from + 3] / 255;
        for (let c = 0; c < 3; c++) {
          icon.data[to + c] = sprite.data[from + c] * alpha + 8 * (1 - alpha);
        }
        icon.data[to + 3] = 255;
      }
    }
    const src = 'perry-' + size + '.png';
    writeFileSync(join(out, src), PNG.sync.write(icon));
    files.push(src);
    return { src, sizes: size + 'x' + size, type: 'image/png' };
  });
  writeFileSync(join(out, 'manifest.webmanifest'), JSON.stringify({
    id: './', name: 'Perry Parry', short_name: 'Perry Parry',
    start_url: './', scope: './', display: 'standalone', orientation: 'landscape',
    background_color: '#080808', theme_color: '#080808', icons
  }));
  files.push('manifest.webmanifest');

  return files;
}

export function buildPwa(out, files) {
  const inventory = {};
  for (const file of files.filter(name => name !== '.nojekyll').sort()) {
    inventory[file] = 'sha256-' + createHash('sha256')
      .update(readFileSync(join(out, file))).digest('base64');
  }
  const source = 'const inventory = ' + JSON.stringify(inventory) + ';\n' +
    readFileSync(new URL('./worker.js', import.meta.url), 'utf8');
  const version = createHash('sha256').update(source).digest('hex');
  writeFileSync(join(out, 'sw.js'), 'const version = "' + version + '";\n' + source);
  files.push('sw.js');
}
