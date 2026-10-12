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

    // type: "all" (predefinito), "movie" o "tv"
    @GetMapping("/api/home")
    public ResponseEntity<List<HomeSectionDto>> getHome(
            @RequestAttribute(AuthFilter.USER_ID) UUID me,
            @RequestParam(defaultValue = "all") String type) {
        return ResponseEntity.ok(homeService.buildHome(me, normalizeFilter(type)));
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
