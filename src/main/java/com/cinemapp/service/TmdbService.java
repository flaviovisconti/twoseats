package com.cinemapp.service;

import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.dto.tmdb.TmdbSearchResponseDto;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.reactive.function.client.WebClient;

import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@Service
public class TmdbService {

    // Titoli e trame in italiano quando TMDB li ha
    private static final String LANGUAGE = "it-IT";
    private static final String REGION = "IT";

    // Le liste (trending, popolari, consigliati...) cambiano lentamente:
    // le tengo in memoria per 30 minuti invece di richiederle a ogni apertura della Home
    private static final Duration CACHE_TTL = Duration.ofMinutes(30);

    private final WebClient webClient;
    private final String apiKey;
    private final Map<String, CachedList> listCache = new ConcurrentHashMap<>();

    private record CachedList(Instant time, TmdbSearchResponseDto value) {
    }

    // Abbiamo rimosso WebClient.Builder dai parametri e lo creiamo direttamente qui dentro!
    public TmdbService(
            @Value("${tmdb.api.base-url}") String baseUrl,
            @Value("${tmdb.api.key}") String apiKey) {
        this.webClient = WebClient.builder().baseUrl(baseUrl).build();
        this.apiKey = apiKey;
    }

    // ---------- Ricerca e dettaglio ----------

    public TmdbSearchResponseDto searchMoviesByTitle(String title) {
        return get("/search/movie", Map.of("query", title), TmdbSearchResponseDto.class);
    }

    // Cerca insieme film, serie TV (e persone, che vanno scartate da chi chiama)
    public TmdbSearchResponseDto searchMulti(String query) {
        return get("/search/multi", Map.of("query", query), TmdbSearchResponseDto.class);
    }

    public TmdbMovieDto getMovieDetails(Long movieId) {
        return get("/movie/" + movieId, Map.of(), TmdbMovieDto.class);
    }

    // mediaType: "movie" oppure "tv"
    public TmdbMovieDto getDetails(String mediaType, String tmdbId) {
        return get("/" + mediaType + "/" + tmdbId, Map.of(), TmdbMovieDto.class);
    }

    // Versione "tollerante" di getDetails: se l'id non è valido o TMDB non risponde
    // restituisce null invece di lanciare un'eccezione
    public TmdbMovieDto findMediaSafely(String mediaType, String tmdbId) {
        try {
            return getDetails(mediaType, tmdbId);
        } catch (Exception e) {
            return null;
        }
    }

    public TmdbMovieDto findMovieSafely(String tmdbId) {
        return findMediaSafely("movie", tmdbId);
    }

    // ---------- Liste (con cache) ----------

    // Film popolari del momento: è la "scaletta" da cui pescano i round del Match
    public TmdbSearchResponseDto getPopularMovies(int page) {
        return getList("/movie/popular", page);
    }

    // timeWindow "week"; mediaType "all", "movie" o "tv"
    public List<TmdbMovieDto> getTrending(String mediaType) {
        return getTrending(mediaType, 1);
    }

    public List<TmdbMovieDto> getTrending(String mediaType, int page) {
        return results(getList("/trending/" + mediaType + "/week", page));
    }

    public List<TmdbMovieDto> getRecommendations(String mediaType, String tmdbId) {
        return results(getList("/" + mediaType + "/" + tmdbId + "/recommendations", 1));
    }

    // I più votati di sempre, ma solo tra i titoli con tanti voti
    // (la lista "top_rated" di TMDB include anche titoli quasi sconosciuti)
    public List<TmdbMovieDto> getAllTimeFavourites(String mediaType) {
        return results(getList("/discover/" + mediaType,
                Map.of("sort_by", "vote_average.desc", "vote_count.gte", 3000)));
    }


    public List<TmdbMovieDto> getNowPlayingMovies() {
        return results(getList("/movie/now_playing", 1));
    }

    public List<TmdbMovieDto> getOnTheAirTv() {
        return results(getList("/tv/on_the_air", 1));
    }

    public List<TmdbMovieDto> getUpcomingMovies() {
        return results(getList("/movie/upcoming", 1));
    }

    // ---------- Supporto ----------

    private TmdbSearchResponseDto getList(String path, int page) {
        return getList(path, Map.of("page", page));
    }

    private TmdbSearchResponseDto getList(String path, Map<String, Object> params) {
        String key = path + "?" + new java.util.TreeMap<>(params);
        CachedList cached = listCache.get(key);
        if (cached != null && cached.time().plus(CACHE_TTL).isAfter(Instant.now())) {
            return cached.value();
        }

        TmdbSearchResponseDto value = get(path, params, TmdbSearchResponseDto.class);
        if (value != null) {
            listCache.put(key, new CachedList(Instant.now(), value));
        }
        return value;
    }

    private List<TmdbMovieDto> results(TmdbSearchResponseDto response) {
        return response == null || response.getResults() == null ? List.of() : response.getResults();
    }

    private <T> T get(String path, Map<String, Object> params, Class<T> type) {
        Map<String, Object> all = new LinkedHashMap<>(params);
        all.put("api_key", apiKey);
        all.put("language", LANGUAGE);
        all.put("region", REGION);

        return webClient.get()
                .uri(uriBuilder -> {
                    uriBuilder.path(path);
                    all.forEach(uriBuilder::queryParam);
                    return uriBuilder.build();
                })
                .retrieve()
                .bodyToMono(type)
                .block();
    }
}
