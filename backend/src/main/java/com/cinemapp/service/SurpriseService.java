package com.cinemapp.service;

import com.cinemapp.dto.home.SurpriseDto;
import com.cinemapp.dto.media.MediaDto;
import com.cinemapp.dto.tmdb.TmdbListDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.dto.tmdb.TmdbNamedDto;
import com.cinemapp.dto.tmdb.TmdbSearchResponseDto;
import com.cinemapp.entity.User;
import com.cinemapp.repository.MovieLogRepository;
import com.cinemapp.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.security.SecureRandom;
import java.time.Year;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Random;
import java.util.Set;
import java.util.UUID;

// "Sorprendimi": pesca un titolo a caso tra quelli che rispettano le scelte dell'utente
// (tipo, umore, tempo, voto minimo, periodo, abbonamenti), saltando quelli già visti
@Service
@RequiredArgsConstructor
public class SurpriseService {

    // Si pesca tra le prime pagine dei più popolari: oltre arrivano titoli quasi sconosciuti
    private static final int MAX_PAGES = 10;
    private static final int MAX_ATTEMPTS = 4;
    private static final int MIN_VOTES = 150;
    private static final Random RANDOM = new SecureRandom();

    private final TmdbService tmdbService;
    private final UserRepository userRepository;
    private final MovieLogRepository movieLogRepository;

    public record Request(String type, String mood, Integer maxRuntime, boolean mine,
                          Double minRating, String era, Set<String> exclude) {
    }

    @Transactional(readOnly = true)
    public SurpriseDto surprise(UUID userId, Request request) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
        List<String> subscriptions = PreferencesService.split(user.getSubscriptions());
        if (request.mine() && subscriptions.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Indica prima i tuoi abbonamenti dal profilo");
        }

        // Niente titoli già visti, non graditi o appena proposti
        Set<String> exclude = new HashSet<>(request.exclude());
        exclude.addAll(PreferencesService.split(user.getDislikedSeeds()));
        movieLogRepository.findDiaryByUserId(userId)
                .forEach(l -> exclude.add(l.mediaTypeOrDefault() + ":" + l.getTmdbId()));

        // "Entrambi": prima film o serie a caso, poi l'altro tipo se il primo non trova niente
        List<String> types = switch (request.type()) {
            case "movie" -> List.of("movie");
            case "tv" -> List.of("tv");
            default -> RANDOM.nextBoolean() ? List.of("movie", "tv") : List.of("tv", "movie");
        };

        for (String type : types) {
            DiscoverFilters filters = filters(type, request, subscriptions);
            MediaDto picked = pick(type, filters, exclude);
            if (picked != null) return describe(type, picked, subscriptions);
        }
        throw new ResponseStatusException(HttpStatus.NOT_FOUND,
                "Con queste scelte non c'è niente che non hai già visto. Prova ad allargarle.");
    }

    private DiscoverFilters filters(String type, Request request, List<String> subscriptions) {
        int[] years = eraYears(request.era());
        return DiscoverFilters.none()
                .withGenres(Moods.genres(request.mood(), type))
                .withProviders(request.mine() ? String.join("|", subscriptions) : null)
                .withMaxRuntime(request.maxRuntime())
                .withMinRating(request.minRating())
                .withYears(years == null ? null : years[0], years == null ? null : years[1])
                .withMinVotes(MIN_VOTES);
    }

    // Periodo scelto -> anni compresi (null = qualsiasi). Valori: classici, 90-2000, recenti, nuovi
    static int[] eraYears(String era) {
        if (era == null) return null;
        int now = Year.now().getValue();
        return switch (era) {
            case "classici" -> new int[]{1900, 1989};
            case "90-2000" -> new int[]{1990, 2009};
            case "recenti" -> new int[]{2010, now};
            case "nuovi" -> new int[]{now - 1, now};
            default -> null;
        };
    }

    // Una pagina a caso tra le prime, poi un titolo a caso; se non c'è niente si riprova
    private MediaDto pick(String type, DiscoverFilters filters, Set<String> exclude) {
        TmdbSearchResponseDto first = tmdbService.discoverPage(type, filters, 1);
        if (first == null || first.getTotalPages() == null || first.getTotalPages() == 0) return null;
        int pages = Math.min(first.getTotalPages(), MAX_PAGES);

        for (int attempt = 0; attempt < MAX_ATTEMPTS; attempt++) {
            int page = attempt == MAX_ATTEMPTS - 1 ? 1 : RANDOM.nextInt(pages) + 1;
            TmdbSearchResponseDto response = page == 1 ? first : tmdbService.discoverPage(type, filters, page);
            MediaDto picked = pickFrom(response == null ? List.of() : response.getResults(), type, exclude, RANDOM);
            if (picked != null) return picked;
        }
        return null;
    }

    static MediaDto pickFrom(List<TmdbMovieDto> results, String type, Set<String> exclude, Random random) {
        List<MediaDto> candidates = new ArrayList<>();
        for (TmdbMovieDto r : results) {
            if (r.getPosterPath() == null) continue;
            MediaDto m = MediaDto.from(r, type);
            if (m.getTitle() != null && !exclude.contains(m.key())) candidates.add(m);
        }
        return candidates.isEmpty() ? null : candidates.get(random.nextInt(candidates.size()));
    }

    // Scheda completa (trama, durata) e i dettagli da mostrare sotto il titolo
    private SurpriseDto describe(String type, MediaDto picked, List<String> subscriptions) {
        TmdbMovieDto full = tmdbService.findMediaSafely(type, picked.getId());
        MediaDto item = full != null ? MediaDto.from(full, type) : picked;

        List<String> details = new ArrayList<>();
        if (full != null && full.getGenres() != null) {
            full.getGenres().stream().limit(3).map(TmdbNamedDto::getName).forEach(details::add);
        }
        if (item.getRuntime() != null && item.getRuntime() > 0) {
            details.add("tv".equals(type) ? "episodi da " + item.getRuntime() + " min"
                    : MatchService.formatMinutes(item.getRuntime()));
        }
        if (item.getVoteAverage() != null && item.getVoteAverage() > 0) {
            details.add(String.format(Locale.ITALY, "%.1f su TMDB", item.getVoteAverage()));
        }

        // Dove vederlo in abbonamento: prima le piattaforme dell'utente
        String service = null;
        boolean mine = false;
        TmdbListDto.CountryProviders it = tmdbService.getWatchProviders(type, item.getId());
        if (it != null && it.getFlatrate() != null && !it.getFlatrate().isEmpty()) {
            TmdbNamedDto own = it.getFlatrate().stream()
                    .filter(p -> p.getProviderId() != null && subscriptions.contains(String.valueOf(p.getProviderId())))
                    .findFirst().orElse(null);
            mine = own != null;
            service = (own != null ? own : it.getFlatrate().get(0)).getProviderName();
        }
        return new SurpriseDto(item, details, service, mine);
    }
}
