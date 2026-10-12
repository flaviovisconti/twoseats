package com.cinemapp.service;

import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.dto.watchlist.WatchlistItemDto;
import com.cinemapp.dto.watchlist.WatchlistRequest;
import com.cinemapp.entity.User;
import com.cinemapp.entity.WatchlistItem;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.repository.WatchlistItemRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class WatchlistService {

    private final WatchlistItemRepository watchlistItemRepository;
    private final UserRepository userRepository;
    private final TmdbService tmdbService;

    @Transactional(readOnly = true)
    public List<WatchlistItemDto> getWatchlist(UUID userId) {
        return watchlistItemRepository.findByUserIdOrderByAddedAtDesc(userId).stream()
                .map(this::toDto)
                .toList();
    }

    @Transactional(readOnly = true)
    public boolean contains(UUID userId, String mediaType, String tmdbId) {
        return watchlistItemRepository.existsByUserIdAndTmdbIdAndMediaType(userId, tmdbId, normalize(mediaType));
    }

    // Aggiungere due volte lo stesso titolo non crea doppioni
    @Transactional
    public WatchlistItemDto add(WatchlistRequest request) {
        if (request.getUserId() == null || request.getTmdbId() == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "userId e tmdbId sono obbligatori");
        }
        String type = normalize(request.getMediaType());

        WatchlistItem existing = watchlistItemRepository
                .findByUserIdAndTmdbIdAndMediaType(request.getUserId(), request.getTmdbId(), type)
                .orElse(null);
        if (existing != null) return toDto(existing);

        User user = userRepository.findById(request.getUserId())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));

        TmdbMovieDto media = tmdbService.findMediaSafely(type, request.getTmdbId());
        if (media == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Titolo non trovato su TMDB");
        }

        WatchlistItem item = WatchlistItem.builder()
                .user(user)
                .tmdbId(request.getTmdbId())
                .mediaType(type)
                .title("tv".equals(type) ? media.getName() : media.getTitle())
                .posterPath(media.getPosterPath())
                .build();

        return toDto(watchlistItemRepository.save(item));
    }

    @Transactional
    public void remove(UUID userId, String mediaType, String tmdbId) {
        watchlistItemRepository
                .findByUserIdAndTmdbIdAndMediaType(userId, tmdbId, normalize(mediaType))
                .ifPresent(watchlistItemRepository::delete);
    }

    private String normalize(String mediaType) {
        return "tv".equals(mediaType) ? "tv" : "movie";
    }

    private WatchlistItemDto toDto(WatchlistItem item) {
        return WatchlistItemDto.builder()
                .tmdbId(item.getTmdbId())
                .mediaType(item.getMediaType())
                .title(item.getTitle())
                .posterPath(item.getPosterPath())
                .addedAt(item.getAddedAt())
                .build();
    }
}
