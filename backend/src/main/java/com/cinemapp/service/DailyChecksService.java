package com.cinemapp.service;

import com.cinemapp.dto.series.SeriesProgressDto;
import com.cinemapp.dto.tmdb.TmdbListDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.dto.tmdb.TmdbNamedDto;
import com.cinemapp.entity.Notification;
import com.cinemapp.entity.SeriesProgress;
import com.cinemapp.entity.User;
import com.cinemapp.entity.WatchlistItem;
import com.cinemapp.repository.SeriesProgressRepository;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.repository.WatchlistItemRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.stream.Collectors;

// Controlli una volta al giorno: titoli della lista "Da vedere" arrivati su un abbonamento
// e nuove stagioni delle serie che si stanno guardando. L'orario si cambia con
// cinemapp.checks.cron (es. "0 * * * * *" per provarlo ogni minuto)
@Slf4j
@Service
@RequiredArgsConstructor
public class DailyChecksService {

    private final UserRepository userRepository;
    private final WatchlistItemRepository watchlistItemRepository;
    private final SeriesProgressRepository seriesProgressRepository;
    private final TmdbService tmdbService;
    private final NotificationService notificationService;
    private final TransactionTemplate transaction;

    @Scheduled(cron = "${cinemapp.checks.cron:0 0 9 * * *}", zone = "Europe/Rome")
    public void runDailyChecks() {
        checkWatchlists();
        checkSeries();
    }

    public void checkWatchlists() {
        for (User user : userRepository.findAll()) {
            List<String> subscriptions = PreferencesService.split(user.getSubscriptions());
            if (subscriptions.isEmpty()) continue;
            try {
                transaction.executeWithoutResult(status -> checkWatchlist(user, subscriptions));
            } catch (Exception e) {
                log.warn("Controllo lista di {} non riuscito: {}", user.getUsername(), e.getMessage());
            }
        }
    }

    private void checkWatchlist(User user, List<String> subscriptions) {
        for (WatchlistItem item : watchlistItemRepository.findByUserIdOrderByAddedAtDesc(user.getId())) {
            TmdbListDto.CountryProviders it = tmdbService.getWatchProviders(item.getMediaType(), item.getTmdbId());
            List<TmdbNamedDto> flatrate = it == null || it.getFlatrate() == null ? List.of() : it.getFlatrate();

            String service = newlyIncluded(item.getKnownProviders(), flatrate, subscriptions);
            if (service != null) {
                notificationService.notifySystem(user, null, Notification.Type.AVAILABLE, null,
                        item.getTmdbId(), item.getMediaType(), item.getTitle(), service);
            }
            String current = providerIds(flatrate);
            if (!current.equals(item.getKnownProviders())) {
                item.setKnownProviders(current);
                watchlistItemRepository.save(item);
            }
        }
    }

    // La piattaforma in abbonamento appena arrivata (rispetto all'ultimo controllo), oppure null.
    // Al primo controllo (known null) non avvisa: il titolo era già lì quando è stato salvato
    static String newlyIncluded(String known, List<TmdbNamedDto> flatrate, List<String> subscriptions) {
        if (known == null) return null;
        Set<String> before = Set.copyOf(PreferencesService.split(known));
        return flatrate.stream()
                .filter(p -> p.getProviderId() != null)
                .filter(p -> !before.contains(String.valueOf(p.getProviderId())))
                .filter(p -> subscriptions.contains(String.valueOf(p.getProviderId())))
                .map(TmdbNamedDto::getProviderName)
                .findFirst()
                .orElse(null);
    }

    private static String providerIds(List<TmdbNamedDto> flatrate) {
        return flatrate.stream()
                .map(TmdbNamedDto::getProviderId)
                .filter(Objects::nonNull)
                .map(String::valueOf)
                .collect(Collectors.toCollection(LinkedHashSet::new))
                .stream().sorted().collect(Collectors.joining(","));
    }

    public void checkSeries() {
        // Una sola richiesta a TMDB per serie, anche se la seguono in tanti
        Map<String, List<SeriesProgressDto.SeasonDto>> seasonsById = new HashMap<>();
        for (SeriesProgress progress : seriesProgressRepository.findAllWithUser()) {
            try {
                List<SeriesProgressDto.SeasonDto> seasons = seasonsById.computeIfAbsent(progress.getTmdbId(), id -> {
                    TmdbMovieDto series = tmdbService.findMediaSafely("tv", id);
                    return series == null ? null : SeriesService.airedSeasons(series);
                });
                if (seasons == null || seasons.isEmpty()) continue;
                transaction.executeWithoutResult(status -> updateSeries(progress, seasons));
            } catch (Exception e) {
                log.warn("Controllo della serie {} non riuscito: {}", progress.getTmdbId(), e.getMessage());
            }
        }
    }

    private void updateSeries(SeriesProgress progress, List<SeriesProgressDto.SeasonDto> seasons) {
        Integer aired = SeriesService.lastAiredSeason(seasons);
        Integer known = progress.getAiredSeasons();
        Integer nextSeason = progress.getNextSeason();
        Integer nextEpisode = progress.getNextEpisode();

        if (known != null && aired != null && aired > known) {
            notificationService.notifySystem(progress.getUser(), null, Notification.Type.NEW_SEASON, null,
                    progress.getTmdbId(), "tv", progress.getTitle(), "Stagione " + aired);
        }
        progress.setAiredSeasons(aired);
        // Nuovi episodi usciti: il "prossimo da vedere" può cambiare
        SeriesService.applyNext(progress, seasons);

        boolean changed = !Objects.equals(known, aired)
                || !Objects.equals(nextSeason, progress.getNextSeason())
                || !Objects.equals(nextEpisode, progress.getNextEpisode());
        if (changed) seriesProgressRepository.save(progress);
    }
}
