package com.cinemapp.service;

import com.cinemapp.dto.series.SeriesProgressDto;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.dto.tmdb.TmdbSeasonDto;
import com.cinemapp.entity.SeriesProgress;
import com.cinemapp.entity.User;
import com.cinemapp.repository.SeriesProgressRepository;
import com.cinemapp.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

// Avanzamento nelle serie TV: ultimo episodio visto e prossimo da guardare
@Service
@RequiredArgsConstructor
public class SeriesService {

    private final SeriesProgressRepository progressRepository;
    private final UserRepository userRepository;
    private final TmdbService tmdbService;

    @Transactional(readOnly = true)
    public SeriesProgressDto get(UUID userId, String tmdbId) {
        List<SeriesProgressDto.SeasonDto> seasons = airedSeasons(details(tmdbId));
        SeriesProgress p = progressRepository.findByUserIdAndTmdbId(userId, tmdbId).orElse(null);
        if (p == null) return new SeriesProgressDto(seasons, null, null, null, null);
        return new SeriesProgressDto(seasons, p.getLastSeason(), p.getLastEpisode(),
                p.getNextSeason(), p.getNextEpisode());
    }

    // Segna come visto fino all'episodio indicato
    @Transactional
    public SeriesProgressDto save(UUID userId, String tmdbId, int season, int episode) {
        TmdbMovieDto series = details(tmdbId);
        List<SeriesProgressDto.SeasonDto> seasons = airedSeasons(series);
        boolean valid = seasons.stream().anyMatch(s -> s.number() == season && episode >= 1 && episode <= s.episodes());
        if (!valid) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Episodio non ancora uscito o inesistente");
        }

        SeriesProgress p = progressRepository.findByUserIdAndTmdbId(userId, tmdbId)
                .orElseGet(() -> SeriesProgress.builder().user(findUser(userId)).tmdbId(tmdbId).build());
        p.setTitle(series.getName());
        p.setPosterPath(series.getPosterPath());
        p.setLastSeason(season);
        p.setLastEpisode(episode);
        p.setAiredSeasons(lastAiredSeason(seasons));
        applyNext(p, seasons);
        progressRepository.save(p);
        return new SeriesProgressDto(seasons, p.getLastSeason(), p.getLastEpisode(),
                p.getNextSeason(), p.getNextEpisode());
    }

    @Transactional
    public void delete(UUID userId, String tmdbId) {
        progressRepository.findByUserIdAndTmdbId(userId, tmdbId).ifPresent(progressRepository::delete);
    }

    // Calcola il prossimo episodio già uscito dopo l'ultimo visto (null se in pari)
    public static void applyNext(SeriesProgress p, List<SeriesProgressDto.SeasonDto> seasons) {
        p.setNextSeason(null);
        p.setNextEpisode(null);
        for (SeriesProgressDto.SeasonDto s : seasons) {
            if (s.number() == p.getLastSeason() && p.getLastEpisode() < s.episodes()) {
                p.setNextSeason(s.number());
                p.setNextEpisode(p.getLastEpisode() + 1);
                return;
            }
            if (s.number() > p.getLastSeason() && s.episodes() > 0) {
                p.setNextSeason(s.number());
                p.setNextEpisode(1);
                return;
            }
        }
    }

    // Stagioni con almeno un episodio uscito (senza gli "Speciali", stagione 0).
    // Per la stagione in corso contano solo gli episodi già andati in onda
    public static List<SeriesProgressDto.SeasonDto> airedSeasons(TmdbMovieDto series) {
        List<SeriesProgressDto.SeasonDto> result = new ArrayList<>();
        if (series == null || series.getSeasons() == null) return result;
        TmdbSeasonDto last = series.getLastEpisodeToAir();
        String today = LocalDate.now().toString();

        for (TmdbSeasonDto s : series.getSeasons()) {
            if (s.getSeasonNumber() == null || s.getSeasonNumber() == 0) continue;
            int episodes = s.getEpisodeCount() == null ? 0 : s.getEpisodeCount();
            if (last != null && last.getSeasonNumber() != null) {
                if (s.getSeasonNumber() > last.getSeasonNumber()) continue;
                if (s.getSeasonNumber().equals(last.getSeasonNumber()) && last.getEpisodeNumber() != null) {
                    episodes = Math.min(episodes, last.getEpisodeNumber());
                }
            } else if (s.getAirDate() == null || s.getAirDate().compareTo(today) > 0) {
                continue;
            }
            if (episodes > 0) {
                result.add(new SeriesProgressDto.SeasonDto(s.getSeasonNumber(),
                        s.getName() != null ? s.getName() : "Stagione " + s.getSeasonNumber(), episodes));
            }
        }
        return result;
    }

    public static Integer lastAiredSeason(List<SeriesProgressDto.SeasonDto> seasons) {
        return seasons.isEmpty() ? null : seasons.get(seasons.size() - 1).number();
    }

    private TmdbMovieDto details(String tmdbId) {
        TmdbMovieDto series = tmdbService.findMediaSafely("tv", tmdbId);
        if (series == null) throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Serie non trovata");
        return series;
    }

    private User findUser(UUID userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
    }
}
