package com.cinemapp.service;

import com.cinemapp.dto.tmdb.TmdbListDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.dto.tmdb.TmdbNamedDto;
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
    private static final String EXCLUDED_TV_GENRES = "10763,10764,10766,10767";

    // Le liste (trending, popolari, consigliati...) cambiano lentamente:
    // le tengo in memoria per 30 minuti invece di richiederle a ogni apertura della Home
    private static final Duration CACHE_TTL = Duration.ofMinutes(30);

    private final WebClient webClient;
    private final String apiKey;
    private final Map<String, CachedList> listCache = new ConcurrentHashMap<>();
    // Generi, piattaforme e disponibilità: stessa durata di cache delle liste
    private final Map<String, Cached<?>> otherCache = new ConcurrentHashMap<>();

    private record CachedList(Instant time, TmdbSearchResponseDto value) {
    }

    private record Cached<T>(Instant time, T value) {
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

    // Ricerca con filtri (generi, piattaforme, durata) per i round del Match, "Stasera" e la Home.
    // Solo titoli con un minimo di voti, per evitare risultati sconosciuti
    public List<TmdbMovieDto> discover(String mediaType, DiscoverFilters filters, int page) {
        return results(discoverPage(mediaType, filters, page));
    }

    // Come discover, ma con il numero totale di pagine (serve per pescare a caso)
    public TmdbSearchResponseDto discoverPage(String mediaType, DiscoverFilters filters, int page) {
        Map<String, Object> params = new LinkedHashMap<>();
        params.put("sort_by", "popularity.desc");
        params.put("vote_count.gte", filters.minVotes());
        params.put("page", page);
        if (filters.genres() != null) params.put("with_genres", filters.genres());
        if (filters.providers() != null) {
            params.put("with_watch_providers", filters.providers());
            params.put("watch_region", REGION);
            params.put("with_watch_monetization_types", "flatrate");
        }
        // Per le serie TMDB filtra sulla durata degli episodi
        if (filters.maxRuntime() != null) params.put("with_runtime.lte", filters.maxRuntime());
        // Niente notiziari, reality, soap opera e talk show: non sono serie da scegliere per la serata
        if ("tv".equals(mediaType)) params.put("without_genres", EXCLUDED_TV_GENRES);
        if (filters.minRating() != null) params.put("vote_average.gte", filters.minRating());
        // Film: data di uscita; serie: data della prima puntata
        String dateField = "tv".equals(mediaType) ? "first_air_date" : "primary_release_date";
        if (filters.fromYear() != null) params.put(dateField + ".gte", filters.fromYear() + "-01-01");
        if (filters.toYear() != null) params.put(dateField + ".lte", filters.toYear() + "-12-31");
        return getList("/discover/" + mediaType, params);
    }

    // Come discover, ma con più generi alternativi ("28|35" = azione O commedia)
    public List<TmdbMovieDto> discoverByGenres(String mediaType, String genreIds, int page) {
        return results(getList("/discover/" + mediaType, Map.of(
                "sort_by", "popularity.desc",
                "vote_count.gte", 200,
                "with_genres", genreIds,
                "page", page)));
    }

    // Generi di TMDB in italiano: id -> nome
    public List<TmdbNamedDto> getGenres(String mediaType) {
        TmdbListDto list = cached("genres:" + mediaType,
                () -> get("/genre/" + mediaType + "/list", Map.of(), TmdbListDto.class));
        return list == null || list.getGenres() == null ? List.of() : list.getGenres();
    }

    // Le piattaforme di streaming disponibili in Italia, dalla più diffusa
    public List<TmdbNamedDto> getProviders(String mediaType) {
        TmdbListDto list = cached("providers:" + mediaType,
                () -> get("/watch/providers/" + mediaType, Map.of("watch_region", REGION), TmdbListDto.class));
        return list == null || list.getResults() == null ? List.of() : list.getResults();
    }

    // Dove si può vedere un titolo in Italia (dati JustWatch tramite TMDB)
    public TmdbListDto.CountryProviders getWatchProviders(String mediaType, String tmdbId) {
        TmdbListDto.ProvidersByCountry all = cached("watch:" + mediaType + ":" + tmdbId,
                () -> get("/" + mediaType + "/" + tmdbId + "/watch/providers", Map.of(),
                        TmdbListDto.ProvidersByCountry.class));
        return all == null || all.getResults() == null ? null : all.getResults().get(REGION);
    }

    // Regista di un film (null se TMDB non lo indica)
    public String getDirector(String movieId) {
        try {
            TmdbListDto credits = get("/movie/" + movieId + "/credits", Map.of(), TmdbListDto.class);
            if (credits == null || credits.getCrew() == null) return null;
            return credits.getCrew().stream()
                    .filter(c -> "Director".equals(c.getJob()))
                    .map(TmdbNamedDto::getName)
                    .findFirst()
                    .orElse(null);
        } catch (Exception e) {
            return null;
        }
    }

    // ---------- Supporto ----------

    @SuppressWarnings("unchecked")
    private <T> T cached(String key, java.util.function.Supplier<T> loader) {
        Cached<?> hit = otherCache.get(key);
        if (hit != null && hit.time().plus(CACHE_TTL).isAfter(Instant.now())) {
            return (T) hit.value();
        }
        T value = loader.get();
        if (value != null) otherCache.put(key, new Cached<>(Instant.now(), value));
        return value;
    }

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
