package com.cinemapp.controller;

import com.cinemapp.dto.home.HomeSectionDto;
import com.cinemapp.dto.media.MediaDto;
import com.cinemapp.dto.media.ProviderDto;
import com.cinemapp.dto.media.WatchProvidersDto;
import com.cinemapp.dto.tmdb.TmdbListDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.dto.tmdb.TmdbNamedDto;
import com.cinemapp.dto.tmdb.TmdbSearchResponseDto;
import com.cinemapp.service.HomeService;
import com.cinemapp.service.TmdbService;
import com.cinemapp.service.Moods;
import com.cinemapp.service.TonightService;
import com.cinemapp.service.SurpriseService;
import com.cinemapp.dto.home.SurpriseDto;
import java.util.Arrays;
import java.util.Set;
import java.util.stream.Collectors;
import com.cinemapp.dto.home.TonightDto;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.Map;
import com.cinemapp.security.AuthFilter;
import org.springframework.web.bind.annotation.RequestAttribute;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.UUID;

@RestController
@RequiredArgsConstructor
public class HomeController {

    private final HomeService homeService;
    private final TmdbService tmdbService;
    private final TonightService tonightService;
    private final SurpriseService surpriseService;

    private static final int MAX_PROVIDERS = 24;

    // type: "all" (predefinito), "movie" o "tv"
    @GetMapping("/api/home")
    public ResponseEntity<List<HomeSectionDto>> getHome(
            @RequestAttribute(AuthFilter.USER_ID) UUID me,
            @RequestParam(defaultValue = "all") String type) {
        return ResponseEntity.ok(homeService.buildHome(me, normalizeFilter(type)));
    }

    // "Cosa guardo stasera?". type: "movie", "tv" o "all"; maxRuntime in minuti;
    // mood: vedi Moods; mine: solo sui propri abbonamenti
    @GetMapping("/api/tonight")
    public ResponseEntity<TonightDto> tonight(
            @RequestAttribute(AuthFilter.USER_ID) UUID me,
            @RequestParam(defaultValue = "all") String type,
            @RequestParam(required = false) Integer maxRuntime,
            @RequestParam(required = false) String mood,
            @RequestParam(defaultValue = "false") boolean mine,
            @RequestParam(defaultValue = "1") int page) {
        return ResponseEntity.ok(tonightService.find(me, normalizeFilter(type), maxRuntime,
                Moods.isValid(mood) ? mood : null, mine, Math.max(1, Math.min(page, 50))));
    }

    // "Sorprendimi": un titolo a caso tra quelli che rispettano le scelte.
    // minRating: voto TMDB minimo; era: classici, 90-2000, recenti, nuovi;
    // exclude: titoli già proposti in questa serata ("movie:1,tv:2")
    @GetMapping("/api/tonight/surprise")
    public ResponseEntity<SurpriseDto> surprise(
            @RequestAttribute(AuthFilter.USER_ID) UUID me,
            @RequestParam(defaultValue = "all") String type,
            @RequestParam(required = false) Integer maxRuntime,
            @RequestParam(required = false) String mood,
            @RequestParam(defaultValue = "false") boolean mine,
            @RequestParam(required = false) Double minRating,
            @RequestParam(required = false) String era,
            @RequestParam(defaultValue = "") String exclude) {
        Set<String> excluded = Arrays.stream(exclude.split(","))
                .filter(k -> k.matches("(movie|tv):\\d+"))
                .limit(100)
                .collect(Collectors.toSet());
        Double rating = minRating == null ? null : Math.max(0, Math.min(minRating, 9));
        return ResponseEntity.ok(surpriseService.surprise(me, new SurpriseService.Request(
                normalizeFilter(type), Moods.isValid(mood) ? mood : null, maxRuntime, mine, rating, era, excluded)));
    }

    // Le piattaforme di streaming in Italia, per scegliere i propri abbonamenti
    @GetMapping("/api/providers")
    public ResponseEntity<List<ProviderDto>> providers() {
        Map<Long, TmdbNamedDto> all = new LinkedHashMap<>();
        for (String type : List.of("movie", "tv")) {
            tmdbService.getProviders(type).stream()
                    .filter(p -> !isStore(p.getProviderName()))
                    .forEach(p -> all.putIfAbsent(p.getProviderId(), p));
        }
        // Prima le piattaforme più diffuse in Italia (non devono finire oltre il limite), poi l'ordine di TMDB
        List<ProviderDto> list = all.values().stream()
                .sorted(Comparator.comparingInt((TmdbNamedDto p) -> italianRank(p.getProviderName()))
                        .thenComparing(p -> p.getDisplayPriority() == null ? Integer.MAX_VALUE : p.getDisplayPriority()))
                .limit(MAX_PROVIDERS)
                .map(p -> new ProviderDto(p.getProviderId(), p.getProviderName(), p.getLogoPath()))
                .toList();
        return ResponseEntity.ok(list);
    }

    // Ricerca unica di film e serie TV
    @GetMapping("/api/search")
    public ResponseEntity<List<MediaDto>> search(@RequestParam String query) {
        TmdbSearchResponseDto response = tmdbService.searchMulti(query);
        if (response == null || response.getResults() == null) {
            return ResponseEntity.ok(List.of());
        }

        List<MediaDto> results = response.getResults().stream()
                .filter(r -> "movie".equals(r.getMediaType()) || "tv".equals(r.getMediaType()))
                .map(r -> MediaDto.from(r, r.getMediaType()))
                .toList();
        return ResponseEntity.ok(results);
    }

    // Scheda completa di un film o di una serie
    @GetMapping("/api/media/{type}/{id}")
    public ResponseEntity<MediaDto> getMedia(@PathVariable String type, @PathVariable String id) {
        String mediaType = normalizeType(type);
        TmdbMovieDto details = tmdbService.findMediaSafely(mediaType, id);
        if (details == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Titolo non trovato");
        }
        return ResponseEntity.ok(MediaDto.from(details, mediaType));
    }

    // Dove vederlo in Italia: abbonamento, noleggio, acquisto
    @GetMapping("/api/media/{type}/{id}/providers")
    public ResponseEntity<WatchProvidersDto> getProviders(@PathVariable String type, @PathVariable String id) {
        TmdbListDto.CountryProviders it = tmdbService.getWatchProviders(normalizeType(type), id);
        if (it == null) {
            return ResponseEntity.ok(new WatchProvidersDto(null, List.of(), List.of(), List.of()));
        }
        return ResponseEntity.ok(WatchProvidersDto.builder()
                .link(it.getLink())
                .streaming(toProviders(it.getFlatrate()))
                .rent(toProviders(it.getRent()))
                .buy(toProviders(it.getBuy()))
                .build());
    }

    // Negozi dove si noleggia o si compra il singolo titolo: non sono abbonamenti
    private static final List<String> STORES = List.of(
            "store", "google play", "amazon video", "rakuten", "chili", "microsoft", "youtube", "justwatch");

    private static final List<String> ITALIAN_ORDER = List.of(
            "netflix", "amazon prime video", "disney", "now", "sky go", "rai", "infinity", "apple tv",
            "paramount", "timvision", "discovery", "crunchyroll");

    static int italianRank(String name) {
        String n = name == null ? "" : name.toLowerCase(java.util.Locale.ROOT);
        for (int i = 0; i < ITALIAN_ORDER.size(); i++) {
            String key = ITALIAN_ORDER.get(i);
            boolean match = key.equals("now") ? n.equals("now") || n.startsWith("now ") : n.contains(key);
            if (match) return i;
        }
        return ITALIAN_ORDER.size();
    }

    static boolean isStore(String name) {
        if (name == null) return true;
        String n = name.toLowerCase(java.util.Locale.ROOT);
        return n.equals("apple tv") || STORES.stream().anyMatch(n::contains);
    }

    private List<ProviderDto> toProviders(List<TmdbNamedDto> list) {
        if (list == null) return List.of();
        return list.stream()
                .map(p -> new ProviderDto(p.getProviderId(), p.getProviderName(), p.getLogoPath()))
                .toList();
    }

    private String normalizeFilter(String type) {
        return switch (type) {
            case "movie", "tv" -> type;
            default -> "all";
        };
    }

    private String normalizeType(String type) {
        if ("movie".equals(type) || "tv".equals(type)) return type;
        throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tipo non valido: usa movie o tv");
    }
}
