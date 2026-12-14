import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';

export default defineConfig({
  plugins: [sveltekit()],
  server: { fs: { allow: ['.', '../assets/audio/music', '../assets/Perry/1 Pink_Monster'] } }
});
