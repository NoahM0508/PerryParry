import adapter from '@sveltejs/adapter-static';

export default {
  kit: {
    adapter: process.env.PERRY_PAGES === '1'
      ? adapter({ pages: 'pages-dist', assets: 'pages-dist' })
      : adapter(),
    paths: { base: process.env.BASE_PATH || '' }
  }
};
