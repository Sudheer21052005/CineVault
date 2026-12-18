// Only the read-only TMDB v3 routes used by CatalogueRepository and ArtworkPolicy.
const routes = [
  /^\/configuration(\/(countries|languages))?$/,
  /^\/watch\/providers\/regions$/,
  /^\/trending\/movie\/week$/,
  /^\/movie\/(popular|now_playing|top_rated)$/,
  /^\/tv\/(popular|airing_today|on_the_air|top_rated)$/,
  /^\/person\/popular$/,
  /^\/discover\/(movie|tv)$/,
  /^\/genre\/(movie|tv)\/list$/,
  /^\/search\/(multi|movie|tv|person|collection|company|keyword)$/,
  /^\/find\/(?!\.{1,2}$)[a-zA-Z0-9_.]{1,100}$/,
  /^\/(movie|tv|person|company|network|keyword|collection)\/\d+(\/images)?$/,
  /^\/person\/\d+\/combined_credits$/,
  /^\/(movie|tv)\/\d+\/(credits|aggregate_credits|videos|reviews|watch\/providers|release_dates|content_ratings|translations|alternative_titles|recommendations|similar)$/,
  /^\/tv\/\d+\/season\/\d+(\/aggregate_credits|\/episode\/\d+(\/images)?)?$/,
];

const parameters = new Set([
  'language', 'page', 'query', 'include_adult', 'external_source',
  'include_image_language', 'sort_by', 'with_genres', 'with_people',
  'with_companies', 'with_networks', 'with_keywords', 'with_original_language',
  'with_origin_country', 'primary_release_year', 'first_air_date_year',
  'primary_release_date.gte', 'primary_release_date.lte',
  'first_air_date.gte', 'first_air_date.lte', 'vote_average.gte',
  'vote_average.lte', 'with_runtime.gte', 'with_runtime.lte',
]);

export default async function catalogue(request) {
  const headers = { 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' };
  const error = status => Response.json({ success: false }, { status, headers });
  if (request.method !== 'GET') return error(405);

  const query = new URL(request.url).searchParams;
  const path = query.get('path');
  if (!path || !routes.some(route => route.test(path))) return error(404);

  const url = new URL('https://api.themoviedb.org/3' + path);
  for (const [name, value] of query) {
    if (parameters.has(name) || (name === 'append_to_response' &&
        ['external_ids', 'external_ids,keywords'].includes(value))) {
      url.searchParams.set(name, value);
    }
  }
  const key = process.env.TMDB_API_KEY;
  if (!key) return error(503);
  url.searchParams.set('api_key', key);

  try {
    const response = await fetch(url, {
      redirect: 'error',
      signal: AbortSignal.timeout(7000),
    });
    const retry = response.headers.get('retry-after');
    if (retry) headers['Retry-After'] = retry;
    if (!response.ok) return error(response.status);
    const body = await response.text();
    if (body.includes(key)) return error(502);
    return Response.json(JSON.parse(body), { headers });
  } catch {
    // Never expose the authenticated URL in upstream errors.
    return error(502);
  }
}
