package com.cinemapp.service;

import com.cinemapp.dto.home.CommunityPick;
import com.cinemapp.dto.home.HomeSectionDto;
import com.cinemapp.dto.media.MediaDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.WatchlistItem;
import com.cinemapp.repository.MovieLogRepository;
import com.cinemapp.repository.SeriesProgressRepository;
import com.cinemapp.dto.tmdb.TmdbListDto;
import com.cinemapp.dto.tmdb.TmdbNamedDto;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.repository.WatchlistItemRepository;
import com.cinemapp.entity.User;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class HomeService {

    private static final int SECTION_SIZE = 20;
    private static final int MIN_SECTION_SIZE = 5;
    private static final double LIKED_RATING = 3.5;

    // Generi TV di TMDB che non sono "serie" da consigliare: notiziari, reality, soap opera, talk show
    private static final Set<Integer> EXCLUDED_TV_GENRES = Set.of(10763, 10764, 10766, 10767);

    private final TmdbService tmdbService;
    private final MovieLogRepository movieLogRepository;
    private final WatchlistItemRepository watchlistItemRepository;
    private final UserRepository userRepository;
    private final FollowService followService;
    private final SeriesProgressRepository seriesProgressRepository;

    // Generi dei film TMDB -> generi delle serie (le serie ne hanno alcuni diversi)
    private static final Map<Integer, Integer> MOVIE_TO_TV_GENRE = Map.ofEntries(
            Map.entry(28, 10759), Map.entry(12, 10759),   // azione, avventura -> Action & Adventure
            Map.entry(878, 10765), Map.entry(14, 10765),  // fantascienza, fantasy -> Sci-Fi & Fantasy
            Map.entry(10752, 10768),                      // guerra -> War & Politics
            Map.entry(35, 35), Map.entry(18, 18), Map.entry(16, 16), Map.entry(99, 99),
            Map.entry(80, 80), Map.entry(9648, 9648), Map.entry(10751, 10751), Map.entry(37, 37));

    // Un titolo da cui partire per chiedere consigli a TMDB
    private record Source(String mediaType, String tmdbId) {
    }

    // filter: "all", "movie" o "tv"
    @Transactional(readOnly = true)
    public List<HomeSectionDto> buildHome(UUID userId, String filter) {
        List<String> types = switch (filter) {
            case "movie" -> List.of("movie");
            case "tv" -> List.of("tv");
            default -> List.of("movie", "tv");
        };

        List<MovieLog> logs = userId == null ? List.of() : movieLogRepository.findDiaryByUserId(userId);
        Set<String> seen = logs.stream()
                .map(l -> l.mediaTypeOrDefault() + ":" + l.getTmdbId())
                .collect(Collectors.toSet());

        // I titoli votati meglio, dal più recente, solo del tipo richiesto
        List<MovieLog> liked = logs.stream()
                .filter(l -> l.getRating() != null && l.getRating() >= LIKED_RATING)
                .filter(l -> types.contains(l.mediaTypeOrDefault()))
                .filter(distinctBy(l -> l.mediaTypeOrDefault() + ":" + l.getTmdbId()))
                .limit(3)
                .toList();

        // La lista "Da vedere", dal titolo aggiunto più di recente, solo del tipo richiesto
        List<WatchlistItem> watchlist = userId == null
                ? List.of()
                : watchlistItemRepository.findByUserIdOrderByAddedAtDesc(userId).stream()
                        .filter(w -> types.contains(w.getMediaType()))
                        .toList();

        User user = userId == null ? null : userRepository.findById(userId).orElse(null);
        List<String> likedSeeds = user == null ? List.of() : PreferencesService.split(user.getLikedSeeds());
        List<String> dislikedSeeds = user == null ? List.of() : PreferencesService.split(user.getDislikedSeeds());
        List<String> favoriteGenres = user == null ? List.of() : PreferencesService.split(user.getFavoriteGenres());
        List<String> subscriptions = user == null ? List.of() : PreferencesService.split(user.getSubscriptions());

        // Nei consigli personali niente titoli già visti, già in lista o indicati come non graditi
        Set<String> personalExclude = new HashSet<>(seen);
        watchlist.forEach(w -> personalExclude.add(w.getMediaType() + ":" + w.getTmdbId()));
        personalExclude.addAll(dislikedSeeds);

        List<MediaDto> top = toMedia(tmdbService.getTrending(trendingType(types)), null).stream()
                .filter(m -> types.contains(m.getMediaType()))
                .limit(10)
                .toList();
        Set<String> topKeys = top.stream().map(MediaDto::key).collect(Collectors.toSet());

        List<HomeSectionDto> sections = new ArrayList<>();
        // Titoli già mostrati: ogni riga evita i doppioni delle righe precedenti
        Set<String> shown = new HashSet<>();

        // 0. Continua a guardare: le serie con un episodio già uscito ancora da vedere
        if (userId != null && types.contains("tv")) {
            List<MediaDto> next = seriesProgressRepository.findByUserIdOrderByUpdatedAtDesc(userId).stream()
                    .filter(p -> !p.isCaughtUp() && p.getPosterPath() != null)
                    .map(p -> MediaDto.builder()
                            .id(p.getTmdbId())
                            .mediaType("tv")
                            .title(p.getTitle())
                            .posterPath(p.getPosterPath())
                            .note("S" + p.getNextSeason() + " · E" + p.getNextEpisode())
                            .build())
                    .toList();
            addSection(sections, shown, Set.of(), "continue", "Continua a guardare",
                    "Il prossimo episodio da vedere", false, next, 1);
        }

        // 0b. Dalla lista "Da vedere", i titoli già inclusi nei tuoi abbonamenti
        if (!subscriptions.isEmpty() && !watchlist.isEmpty()) {
            List<MediaDto> ready = watchlist.stream()
                    .limit(SECTION_SIZE)
                    .map(w -> {
                        String service = includedService(w.getMediaType(), w.getTmdbId(), subscriptions);
                        return service == null ? null : MediaDto.builder()
                                .id(w.getTmdbId())
                                .mediaType(w.getMediaType())
                                .title(w.getTitle())
                                .posterPath(w.getPosterPath())
                                .note("Su " + service)
                                .build();
                    })
                    .filter(java.util.Objects::nonNull)
                    .toList();
            addSection(sections, shown, Set.of(), "list_ready", "Dalla tua lista, pronti da guardare",
                    "Già inclusi nei tuoi abbonamenti", false, ready, 1);
        }

        // 1. Consigliati per te: dai titoli votati meglio e da quelli che vuoi vedere
        // (se ho più titoli amati, il primo avrà una riga tutta sua: "Perché ti è piaciuto")
        List<Source> sources = new ArrayList<>();
        (liked.size() > 1 ? liked.subList(1, liked.size()) : liked)
                .forEach(l -> sources.add(new Source(l.mediaTypeOrDefault(), l.getTmdbId())));
        watchlist.stream().limit(3)
                .forEach(w -> sources.add(new Source(w.getMediaType(), w.getTmdbId())));
        // Titoli indicati come piaciuti nell'onboarding: servono finché ci sono pochi voti
        if (sources.size() < 4) {
            likedSeeds.stream()
                    .map(k -> k.split(":"))
                    .filter(k -> types.contains(k[0]))
                    .limit(4 - sources.size())
                    .forEach(k -> sources.add(new Source(k[0], k[1])));
        }

        if (!sources.isEmpty()) {
            List<MediaDto> picks = interleave(sources.stream()
                    .map(src -> toMedia(tmdbService.getRecommendations(src.mediaType(), src.tmdbId()),
                            src.mediaType()))
                    .toList());
            String subtitle = !liked.isEmpty() && !watchlist.isEmpty()
                    ? "In base ai tuoi voti e alla tua lista Da vedere"
                    : !liked.isEmpty()
                            ? "In base ai titoli che hai votato meglio"
                            : !watchlist.isEmpty()
                                    ? "In base alla tua lista Da vedere"
                                    : "In base ai titoli che ti sono piaciuti";
            addSection(sections, shown, personalExclude, "for_you", "Consigliati per te",
                    subtitle, false, picks);
        } else if (!favoriteGenres.isEmpty()) {
            // Nessun titolo da cui partire, ma generi preferiti: i più popolari di quei generi
            List<MediaDto> picks = interleave(types.stream()
                    .map(t -> {
                        String genres = genresFor(t, favoriteGenres);
                        return genres.isEmpty() ? List.<MediaDto>of()
                                : toMedia(tmdbService.discoverByGenres(t, genres, 1), t);
                    })
                    .toList());
            addSection(sections, shown, personalExclude, "for_you", "Consigliati per te",
                    "In base ai generi che preferisci", false, picks);
        } else {
            // Nessun voto e lista vuota: i titoli di tendenza subito dopo la Top 10
            Set<String> exclude = new HashSet<>(personalExclude);
            exclude.addAll(topKeys);
            List<MediaDto> picks = new ArrayList<>(toMedia(tmdbService.getTrending(trendingType(types)), null));
            picks.addAll(toMedia(tmdbService.getTrending(trendingType(types), 2), null));
            picks = picks.stream().filter(m -> types.contains(m.getMediaType())).toList();
            addSection(sections, shown, exclude, "for_you", "Consigliati per te",
                    "Vota qualche titolo o salvane uno in Da vedere: i consigli diventeranno su misura per te",
                    false, picks);
        }

        // 2. Top 10 della settimana: la classifica non evita i doppioni, è una classifica
        if (!top.isEmpty()) {
            sections.add(HomeSectionDto.builder()
                    .key("top10")
                    .title(switch (filter) {
                        case "movie" -> "Top 10 film della settimana";
                        case "tv" -> "Top 10 serie TV della settimana";
                        default -> "Top 10 della settimana";
                    })
                    .ranked(true)
                    .items(top)
                    .build());
        }

        // 2a. Popolari sui tuoi abbonamenti (nei generi preferiti, se li hai indicati)
        if (!subscriptions.isEmpty()) {
            String services = String.join("|", subscriptions);
            List<MediaDto> included = interleave(types.stream()
                    .map(t -> {
                        String genres = favoriteGenres.isEmpty() ? null : genresFor(t, favoriteGenres);
                        DiscoverFilters filters = DiscoverFilters.none()
                                .withProviders(services)
                                .withGenres(genres == null || genres.isEmpty() ? null : genres)
                                .withMinVotes(200);
                        return toMedia(tmdbService.discover(t, filters, 1), t);
                    })
                    .toList());
            addSection(sections, shown, personalExclude, "my_services", "Inclusi nei tuoi abbonamenti",
                    favoriteGenres.isEmpty() ? "Senza pagare altro" : "Nei generi che preferisci, senza pagare altro",
                    false, included);
        }

        // 2b. Visti da chi segui, negli ultimi 30 giorni
        Set<UUID> followed = followService.followedIds(userId);
        if (!followed.isEmpty()) {
            List<MediaDto> friends = movieLogRepository
                    .findRecentByUsers(followed, LocalDateTime.now().minusDays(30), PageRequest.of(0, 60))
                    .stream()
                    .filter(l -> types.contains(l.mediaTypeOrDefault()))
                    .map(l -> MediaDto.builder()
                            .id(l.getTmdbId())
                            .mediaType(l.mediaTypeOrDefault())
                            .title(l.getMovieTitle())
                            .posterPath(l.getPosterPath())
                            .build())
                    .toList();
            addSection(sections, shown, Set.of(), "friends", "Visti da chi segui", null, false, friends,
                    3);
        }

        // 3. Perché ti è piaciuto <titolo>
        if (liked.size() > 1) {
            MovieLog favourite = liked.get(0);
            List<MediaDto> picks = toMedia(
                    tmdbService.getRecommendations(favourite.mediaTypeOrDefault(), favourite.getTmdbId()),
                    favourite.mediaTypeOrDefault());
            String title = favourite.getMovieTitle() != null ? favourite.getMovieTitle() : "un titolo che hai amato";
            addSection(sections, shown, personalExclude, "because", "Perché ti è piaciuto " + title,
                    null, false, picks);
        }

        // 4. Novità: al cinema e/o in onda adesso
        List<List<MediaDto>> fresh = new ArrayList<>();
        if (types.contains("movie")) fresh.add(toMedia(tmdbService.getNowPlayingMovies(), "movie"));
        if (types.contains("tv")) fresh.add(toMedia(tmdbService.getOnTheAirTv(), "tv"));
        addSection(sections, shown, Set.of(), "now",
                switch (filter) {
                    case "movie" -> "Ora al cinema";
                    case "tv" -> "Nuovi episodi in onda";
                    default -> "Al cinema e in onda ora";
                },
                null, false, interleave(fresh));

        // 5. Più visti su Cinemapp negli ultimi 30 giorni
        List<MediaDto> community = movieLogRepository
                .findCommunityPicks(LocalDateTime.now().minusDays(30), PageRequest.of(0, SECTION_SIZE))
                .stream()
                .filter(p -> types.contains(p.mediaType()))
                .map(this::toMedia)
                .toList();
        addSection(sections, shown, Set.of(), "community", "Più visti su Cinemapp",
                "Registrati dalla community nell'ultimo mese", false, community);

        // 6. I più amati di sempre
        addSection(sections, shown, Set.of(), "top_rated", "I più amati di sempre", null, false,
                interleave(types.stream().map(t -> toMedia(tmdbService.getAllTimeFavourites(t), t)).toList()));

        // 7. In arrivo al cinema (solo film)
        if (types.contains("movie")) {
            addSection(sections, shown, Set.of(), "upcoming", "In arrivo al cinema", null, false,
                    toMedia(tmdbService.getUpcomingMovies(), "movie"));
        }

        return sections;
    }

    // Aggiunge una riga togliendo i titoli già mostrati (e, se serve, quelli già visti);
    // una riga con troppo pochi titoli non viene mostrata
    private void addSection(List<HomeSectionDto> sections, Set<String> shown, Set<String> exclude,
                            String key, String title, String subtitle, boolean ranked, List<MediaDto> items) {
        addSection(sections, shown, exclude, key, title, subtitle, ranked, items, MIN_SECTION_SIZE);
    }

    private void addSection(List<HomeSectionDto> sections, Set<String> shown, Set<String> exclude,
                            String key, String title, String subtitle, boolean ranked, List<MediaDto> items,
                            int minSize) {
        List<MediaDto> filtered = items.stream()
                .filter(m -> !shown.contains(m.key()) && !exclude.contains(m.key()))
                .filter(distinctBy(MediaDto::key))
                .limit(SECTION_SIZE)
                .toList();
        if (filtered.size() < minSize) return;

        filtered.forEach(m -> shown.add(m.key()));
        sections.add(HomeSectionDto.builder()
                .key(key)
                .title(title)
                .subtitle(subtitle)
                .ranked(ranked)
                .items(filtered)
                .build());
    }

    // Converte risultati TMDB, scartando persone e titoli senza locandina.
    // mediaType null = la lista è mista e ogni risultato dice il suo tipo
    private List<MediaDto> toMedia(List<TmdbMovieDto> results, String mediaType) {
        return results.stream()
                .filter(r -> r.getPosterPath() != null)
                .filter(r -> !isExcludedTv(r, mediaType))
                .map(r -> {
                    String type = mediaType != null ? mediaType : r.getMediaType();
                    return "movie".equals(type) || "tv".equals(type) ? MediaDto.from(r, type) : null;
                })
                .filter(m -> m != null && m.getTitle() != null)
                .toList();
    }

    private boolean isExcludedTv(TmdbMovieDto r, String mediaType) {
        String type = mediaType != null ? mediaType : r.getMediaType();
        return "tv".equals(type) && r.getGenreIds() != null
                && r.getGenreIds().stream().anyMatch(EXCLUDED_TV_GENRES::contains);
    }

    private MediaDto toMedia(CommunityPick pick) {
        return MediaDto.builder()
                .id(pick.tmdbId())
                .mediaType(pick.mediaType())
                .title(pick.title())
                .posterPath(pick.posterPath())
                .build();
    }

    // Il nome della prima piattaforma in abbonamento dell'utente che include il titolo, oppure null
    private String includedService(String mediaType, String tmdbId, List<String> subscriptions) {
        try {
            TmdbListDto.CountryProviders it = tmdbService.getWatchProviders(mediaType, tmdbId);
            if (it == null || it.getFlatrate() == null) return null;
            return it.getFlatrate().stream()
                    .filter(p -> p.getProviderId() != null && subscriptions.contains(String.valueOf(p.getProviderId())))
                    .map(TmdbNamedDto::getProviderName)
                    .findFirst()
                    .orElse(null);
        } catch (Exception e) {
            return null;
        }
    }

    // Generi preferiti (salvati come generi dei film) nel formato di discover: "28|35" = l'uno O l'altro
    private String genresFor(String type, List<String> movieGenres) {
        return movieGenres.stream()
                .map(Integer::valueOf)
                .map(g -> "tv".equals(type) ? MOVIE_TO_TV_GENRE.get(g) : g)
                .filter(java.util.Objects::nonNull)
                .distinct()
                .map(String::valueOf)
                .collect(Collectors.joining("|"));
    }

    private String trendingType(List<String> types) {
        return types.size() == 1 ? types.get(0) : "all";
    }

    // Alterna gli elementi di più liste (A1, B1, A2, B2...) per mescolare film e serie
    private List<MediaDto> interleave(List<List<MediaDto>> lists) {
        List<MediaDto> result = new ArrayList<>();
        int max = lists.stream().mapToInt(List::size).max().orElse(0);
        for (int i = 0; i < max; i++) {
            for (List<MediaDto> list : lists) {
                if (i < list.size()) result.add(list.get(i));
            }
        }
        return result;
    }

    private static <T> java.util.function.Predicate<T> distinctBy(Function<T, String> key) {
        Map<String, Boolean> seen = new LinkedHashMap<>();
        return item -> seen.putIfAbsent(key.apply(item), true) == null;
    }
}
