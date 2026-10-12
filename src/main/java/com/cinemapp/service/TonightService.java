package com.cinemapp.service;

import com.cinemapp.dto.home.TonightDto;
import com.cinemapp.dto.media.MediaDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.entity.User;
import com.cinemapp.repository.MovieLogRepository;
import com.cinemapp.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

// "Cosa guardo stasera?": titoli filtrati per umore, tempo a disposizione e abbonamenti
@Service
@RequiredArgsConstructor
public class TonightService {

    private static final int MIN_VOTES = 100;

    private final TmdbService tmdbService;
    private final UserRepository userRepository;
    private final MovieLogRepository movieLogRepository;

    // type: "movie", "tv" o "all"; mine: solo titoli inclusi nei propri abbonamenti
    @Transactional(readOnly = true)
    public TonightDto find(UUID userId, String type, Integer maxRuntime, String mood, boolean mine, int page) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
        List<String> subscriptions = PreferencesService.split(user.getSubscriptions());
        if (mine && subscriptions.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT,
                    "Indica prima i tuoi abbonamenti dal profilo");
        }

        // Niente titoli già visti o segnati come non graditi
        Set<String> exclude = new HashSet<>(PreferencesService.split(user.getDislikedSeeds()));
        movieLogRepository.findDiaryByUserId(userId)
                .forEach(l -> exclude.add(l.mediaTypeOrDefault() + ":" + l.getTmdbId()));

        List<String> types = switch (type) {
            case "movie" -> List.of("movie");
            case "tv" -> List.of("tv");
            default -> List.of("movie", "tv");
        };

        List<List<MediaDto>> lists = new ArrayList<>();
        boolean hasMore = false;
        for (String t : types) {
            DiscoverFilters filters = DiscoverFilters.none()
                    .withGenres(Moods.genres(mood, t))
                    .withProviders(mine ? String.join("|", subscriptions) : null)
                    .withMaxRuntime(maxRuntime)
                    .withMinVotes(MIN_VOTES);
            List<TmdbMovieDto> results = tmdbService.discover(t, filters, page);
            hasMore |= results.size() >= 20;
            lists.add(results.stream()
                    .filter(r -> r.getPosterPath() != null)
                    .map(r -> MediaDto.from(r, t))
                    .filter(m -> m.getTitle() != null && !exclude.contains(m.key()))
                    .toList());
        }

        // Film e serie alternati
        List<MediaDto> items = new ArrayList<>();
        int max = lists.stream().mapToInt(List::size).max().orElse(0);
        for (int i = 0; i < max; i++) {
            for (List<MediaDto> list : lists) {
                if (i < list.size()) items.add(list.get(i));
            }
        }
        return new TonightDto(items, page, hasMore);
    }
}
