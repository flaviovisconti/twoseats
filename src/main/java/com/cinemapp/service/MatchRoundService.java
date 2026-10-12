package com.cinemapp.service;

import com.cinemapp.dto.media.MediaDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.entity.MatchSession;
import com.cinemapp.entity.WatchlistItem;
import com.cinemapp.repository.WatchlistItemRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.Set;
import java.util.stream.Collectors;

// Sceglie i titoli di un round del Match. La lista viene calcolata una volta sola
// e salvata nella stanza: entrambi gli utenti vedono gli stessi titoli, nello stesso ordine.
@Service
@RequiredArgsConstructor
public class MatchRoundService {

    public static final int ROUND_SIZE = 10;
    private static final int MAX_PAGES = 5;

    private final TmdbService tmdbService;
    private final WatchlistItemRepository watchlistItemRepository;
    private final ObjectMapper json = JsonMapper.builder().build();

    // Restituisce i titoli del round attuale, generandoli se servono.
    // La sessione va letta con il lock (findByRoomCodeForUpdate) e salvata da chi chiama.
    public List<MediaDto> getOrCreateRound(MatchSession session) {
        if (session.getRoundItems() != null) {
            return readItems(session.getRoundItems());
        }

        List<MediaDto> items = "watchlists".equals(session.getSource())
                ? fromWatchlists(session)
                : fromDiscover(session);

        if (items.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND,
                    "Nessun titolo disponibile con questi filtri. Provate un'altra combinazione.");
        }

        session.setRoundItems(json.writeValueAsString(items));
        Set<String> used = usedKeys(session);
        items.forEach(m -> used.add(m.key()));
        session.setUsedKeys(String.join(",", used));
        return items;
    }

    // Titoli popolari (con eventuali filtri), saltando quelli già proposti nei round precedenti
    private List<MediaDto> fromDiscover(MatchSession session) {
        String type = session.mediaTypeOrDefault();
        Set<String> used = usedKeys(session);
        int startPage = session.getMoviePage() != null ? session.getMoviePage() : 1;

        List<MediaDto> items = new ArrayList<>();
        for (int page = startPage; page < startPage + MAX_PAGES && items.size() < ROUND_SIZE; page++) {
            for (TmdbMovieDto r : tmdbService.discover(type, session.getGenreId(), session.getProviderId(), page)) {
                MediaDto m = MediaDto.from(r, type);
                if (r.getPosterPath() == null || used.contains(m.key()) || containsKey(items, m)) continue;
                items.add(m);
                if (items.size() == ROUND_SIZE) break;
            }
        }
        return items;
    }

    // Dalle liste "Da vedere" di entrambi: prima i titoli che hanno tutti e due,
    // poi gli altri mescolati, e se non bastano titoli simili a quelli in lista
    private List<MediaDto> fromWatchlists(MatchSession session) {
        if (session.getUser2() == null) {
            throw new ResponseStatusException(HttpStatus.CONFLICT,
                    "In attesa che entri l'altra persona: il round nasce dalle liste di entrambi");
        }
        String type = session.mediaTypeOrDefault();
        Set<String> used = usedKeys(session);

        Map<String, WatchlistItem> first = byKey(session.getUser1().getId(), type);
        Map<String, WatchlistItem> second = byKey(session.getUser2().getId(), type);

        List<WatchlistItem> shared = first.keySet().stream()
                .filter(second::containsKey).map(first::get).collect(Collectors.toCollection(ArrayList::new));
        List<WatchlistItem> others = new ArrayList<>();
        first.forEach((k, w) -> { if (!second.containsKey(k)) others.add(w); });
        second.forEach((k, w) -> { if (!first.containsKey(k)) others.add(w); });

        // Ordine casuale ma uguale per entrambi: il seme dipende da stanza e round
        Random random = new Random(session.getId().hashCode() * 31L + session.roundOrDefault());
        Collections.shuffle(shared, random);
        Collections.shuffle(others, random);

        List<MediaDto> items = new ArrayList<>();
        for (WatchlistItem w : concat(shared, others)) {
            if (items.size() == ROUND_SIZE) break;
            if (w.getPosterPath() == null || used.contains(type + ":" + w.getTmdbId())) continue;
            MediaDto full = details(type, w);
            if (full != null) items.add(full);
        }

        // Liste corte: completo con titoli simili a quelli in lista
        for (WatchlistItem w : concat(shared, others)) {
            if (items.size() >= ROUND_SIZE) break;
            for (TmdbMovieDto r : tmdbService.getRecommendations(type, w.getTmdbId())) {
                MediaDto m = MediaDto.from(r, type);
                if (r.getPosterPath() == null || used.contains(m.key()) || containsKey(items, m)) continue;
                items.add(m);
                if (items.size() == ROUND_SIZE) break;
            }
        }
        return items;
    }

    // La lista "Da vedere" ha titolo e locandina, ma per lo swipe serve anche la trama
    private MediaDto details(String type, WatchlistItem w) {
        TmdbMovieDto full = tmdbService.findMediaSafely(type, w.getTmdbId());
        if (full == null) return null;
        return MediaDto.from(full, type);
    }

    private Map<String, WatchlistItem> byKey(java.util.UUID userId, String type) {
        Map<String, WatchlistItem> map = new LinkedHashMap<>();
        for (WatchlistItem w : watchlistItemRepository.findByUserIdOrderByAddedAtDesc(userId)) {
            if (type.equals(w.getMediaType())) map.put(type + ":" + w.getTmdbId(), w);
        }
        return map;
    }

    private Set<String> usedKeys(MatchSession session) {
        String raw = session.getUsedKeys();
        if (raw == null || raw.isBlank()) return new LinkedHashSet<>();
        return new LinkedHashSet<>(Arrays.asList(raw.split(",")));
    }

    private List<MediaDto> readItems(String raw) {
        return json.readValue(raw, new TypeReference<List<MediaDto>>() { });
    }

    private boolean containsKey(List<MediaDto> items, MediaDto m) {
        return items.stream().anyMatch(i -> i.key().equals(m.key()));
    }

    private static <T> List<T> concat(List<T> a, List<T> b) {
        List<T> all = new ArrayList<>(a);
        all.addAll(b);
        return all;
    }
}
