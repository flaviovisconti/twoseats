package com.cinemapp.service;

import com.cinemapp.dto.media.MediaDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.entity.MatchSession;
import com.cinemapp.entity.User;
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
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.Set;
import java.util.TreeMap;
import java.util.stream.Collectors;

// Sceglie i titoli di un round del Match. La lista viene calcolata una volta sola
// e salvata nella stanza: tutti vedono gli stessi titoli, nello stesso ordine.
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

    // Filtri della stanza nel formato di TMDB. Il genere scelto a mano vale più dell'umore
    public DiscoverFilters filtersFor(MatchSession session) {
        String type = session.mediaTypeOrDefault();
        String genres = session.getGenreId() != null
                ? String.valueOf(session.getGenreId())
                : Moods.genres(session.getMood(), type);
        String providers = session.getProviderId() != null
                ? String.valueOf(session.getProviderId())
                : Boolean.TRUE.equals(session.getOurServices()) ? sharedServices(session.memberUsers()) : null;
        return DiscoverFilters.none()
                .withGenres(genres)
                .withProviders(providers)
                .withMaxRuntime(session.getMaxRuntime());
    }

    // Le piattaforme che hanno tutti; se non ce n'è una in comune, quelle di almeno una persona
    // (si guarda dall'account di chi ce l'ha). null se nessuno ha indicato abbonamenti
    static String sharedServices(List<User> users) {
        List<Set<String>> all = users.stream()
                .map(u -> Set.copyOf(PreferencesService.split(u.getSubscriptions())))
                .filter(s -> !s.isEmpty())
                .toList();
        if (all.isEmpty()) return null;

        Set<String> common = new LinkedHashSet<>(all.get(0));
        all.forEach(common::retainAll);
        Set<String> chosen = common;
        if (chosen.isEmpty()) {
            chosen = new LinkedHashSet<>();
            all.forEach(chosen::addAll);
        }
        return chosen.stream().sorted().collect(Collectors.joining("|"));
    }

    // Titoli popolari (con eventuali filtri), saltando quelli già proposti nei round precedenti
    private List<MediaDto> fromDiscover(MatchSession session) {
        String type = session.mediaTypeOrDefault();
        DiscoverFilters filters = filtersFor(session);
        Set<String> used = usedKeys(session);
        int startPage = session.getMoviePage() != null ? session.getMoviePage() : 1;

        List<MediaDto> items = new ArrayList<>();
        for (int page = startPage; page < startPage + MAX_PAGES && items.size() < ROUND_SIZE; page++) {
            for (TmdbMovieDto r : tmdbService.discover(type, filters, page)) {
                MediaDto m = MediaDto.from(r, type);
                if (r.getPosterPath() == null || used.contains(m.key()) || containsKey(items, m)) continue;
                items.add(m);
                if (items.size() == ROUND_SIZE) break;
            }
        }
        return items;
    }

    // Dalle liste "Da vedere" di tutti: prima i titoli presenti in più liste,
    // poi gli altri, e se non bastano titoli simili a quelli in lista
    private List<MediaDto> fromWatchlists(MatchSession session) {
        List<User> users = session.memberUsers();
        if (users.size() < 2) {
            throw new ResponseStatusException(HttpStatus.CONFLICT,
                    "In attesa che entri qualcun altro: il round nasce dalle liste di tutti");
        }
        String type = session.mediaTypeOrDefault();
        Set<String> used = usedKeys(session);

        // Per ogni titolo, in quante liste compare
        Map<String, WatchlistItem> items = new LinkedHashMap<>();
        Map<String, Integer> counts = new LinkedHashMap<>();
        for (User user : users) {
            for (WatchlistItem w : watchlistItemRepository.findByUserIdOrderByAddedAtDesc(user.getId())) {
                if (!type.equals(w.getMediaType())) continue;
                String key = type + ":" + w.getTmdbId();
                items.putIfAbsent(key, w);
                counts.merge(key, 1, Integer::sum);
            }
        }

        // Ordine casuale ma uguale per tutti: il seme dipende da stanza e round.
        // I gruppi vanno da chi è in più liste a chi è in una sola
        Random random = new Random(session.getId().hashCode() * 31L + session.roundOrDefault());
        TreeMap<Integer, List<WatchlistItem>> byCount = new TreeMap<>(Comparator.reverseOrder());
        counts.forEach((key, count) -> byCount.computeIfAbsent(count, c -> new ArrayList<>()).add(items.get(key)));
        List<WatchlistItem> ordered = new ArrayList<>();
        byCount.values().forEach(group -> {
            Collections.shuffle(group, random);
            ordered.addAll(group);
        });

        Integer maxRuntime = session.getMaxRuntime();
        List<MediaDto> result = new ArrayList<>();
        for (WatchlistItem w : ordered) {
            if (result.size() == ROUND_SIZE) break;
            if (w.getPosterPath() == null || used.contains(type + ":" + w.getTmdbId())) continue;
            MediaDto full = details(type, w);
            if (full == null) continue;
            if (maxRuntime != null && full.getRuntime() != null && full.getRuntime() > maxRuntime) continue;
            result.add(full);
        }

        // Liste corte: completo con titoli simili a quelli in lista
        for (WatchlistItem w : ordered) {
            if (result.size() >= ROUND_SIZE) break;
            for (TmdbMovieDto r : tmdbService.getRecommendations(type, w.getTmdbId())) {
                MediaDto m = MediaDto.from(r, type);
                if (r.getPosterPath() == null || used.contains(m.key()) || containsKey(result, m)) continue;
                result.add(m);
                if (result.size() == ROUND_SIZE) break;
            }
        }
        return result;
    }

    // La lista "Da vedere" ha titolo e locandina, ma per lo swipe servono anche trama e durata
    private MediaDto details(String type, WatchlistItem w) {
        TmdbMovieDto full = tmdbService.findMediaSafely(type, w.getTmdbId());
        if (full == null) return null;
        return MediaDto.from(full, type);
    }

    private Set<String> usedKeys(MatchSession session) {
        String raw = session.getUsedKeys();
        if (raw == null || raw.isBlank()) return new LinkedHashSet<>();
        return new LinkedHashSet<>(Arrays.asList(raw.split(",")));
    }

    public List<MediaDto> readItems(String raw) {
        return json.readValue(raw, new TypeReference<List<MediaDto>>() { });
    }

    private boolean containsKey(List<MediaDto> items, MediaDto m) {
        return items.stream().anyMatch(i -> i.key().equals(m.key()));
    }
}
