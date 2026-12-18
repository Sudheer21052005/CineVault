import assert from 'node:assert/strict';
import test from 'node:test';
import catalogue from '../netlify/functions/tmdb.mjs';

function request(path, params = {}, method = 'GET') {
  const query = new URLSearchParams({path, ...params});
  return catalogue(new Request('https://example.org/?' + query, {method}));
}

test('only fixed-origin catalogue reads use the server key', async t => {
  const previous = process.env.TMDB_API_KEY;
  process.env.TMDB_API_KEY = 'server-test-key';
  t.after(() => {
    if (previous === undefined) delete process.env.TMDB_API_KEY;
    else process.env.TMDB_API_KEY = previous;
  });
  const upstream = t.mock.method(globalThis, 'fetch', async () => Response.json([]));
  for (const path of ['/account/1', '/authentication/token/new', '/find/..',
    '//example.org', '/movie/1/../../account', '/movie/1%2Fcredits']) {
    assert.equal((await request(path)).status, 404);
  }
  assert.equal((await request('/movie/1', {}, 'POST')).status, 405);
  assert.equal(upstream.mock.callCount(), 0);

  const result = await request('/discover/tv', {
    api_key: 'client', session_id: 'private', with_genres: '18|35',
    append_to_response: 'account_states', 'first_air_date.gte': '2025-01-01',
  });
  assert.deepEqual(await result.json(), []);
  const [url, options] = upstream.mock.calls[0].arguments;
  assert.equal(url.origin + url.pathname, 'https://api.themoviedb.org/3/discover/tv');
  assert.equal(options.redirect, 'error');
  assert.deepEqual(Object.fromEntries(url.searchParams), {
    api_key: 'server-test-key', with_genres: '18|35', 'first_air_date.gte': '2025-01-01',
  });

  upstream.mock.mockImplementation(async () =>
    new Response('server-test-key', {status: 429, headers: {'Retry-After': '3'}}));
  const limited = await request('/person/525/combined_credits');
  assert.equal(limited.status, 429);
  assert.equal(limited.headers.get('retry-after'), '3');
  assert.ok(!(await limited.text()).includes('server-test-key'));
  upstream.mock.mockImplementation(async () => Response.json({echo: 'server-test-key'}));
  assert.equal((await request('/tv/1/season/0/episode/2/images')).status, 502);
});
