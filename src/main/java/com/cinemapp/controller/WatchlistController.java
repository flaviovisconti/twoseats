package com.cinemapp.controller;

import com.cinemapp.dto.watchlist.WatchlistItemDto;
import com.cinemapp.dto.watchlist.WatchlistRequest;
import com.cinemapp.dto.watchlist.WatchlistStatus;
import com.cinemapp.service.WatchlistService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

// Lista "Da vedere": i titoli che l'utente vuole guardare in futuro
@RestController
@RequiredArgsConstructor
public class WatchlistController {

    private final WatchlistService watchlistService;

    @GetMapping("/api/watchlist/{user_id}")
    public ResponseEntity<List<WatchlistItemDto>> getWatchlist(@PathVariable("user_id") UUID userId) {
        return ResponseEntity.ok(watchlistService.getWatchlist(userId));
    }

    @GetMapping("/api/watchlist/{user_id}/{type}/{tmdb_id}")
    public ResponseEntity<WatchlistStatus> contains(
            @PathVariable("user_id") UUID userId,
            @PathVariable("type") String type,
            @PathVariable("tmdb_id") String tmdbId) {
        return ResponseEntity.ok(new WatchlistStatus(watchlistService.contains(userId, type, tmdbId)));
    }

    @PostMapping("/api/watchlist")
    public ResponseEntity<WatchlistItemDto> add(@RequestBody WatchlistRequest request) {
        return ResponseEntity.ok(watchlistService.add(request));
    }

    @DeleteMapping("/api/watchlist/{user_id}/{type}/{tmdb_id}")
    public ResponseEntity<Void> remove(
            @PathVariable("user_id") UUID userId,
            @PathVariable("type") String type,
            @PathVariable("tmdb_id") String tmdbId) {
        watchlistService.remove(userId, type, tmdbId);
        return ResponseEntity.noContent().build();
    }
}
