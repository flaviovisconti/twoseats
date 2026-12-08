package com.cinemapp.repository;

import com.cinemapp.entity.WatchlistItem;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface WatchlistItemRepository extends JpaRepository<WatchlistItem, UUID> {

    List<WatchlistItem> findByUserIdOrderByAddedAtDesc(UUID userId);

    Optional<WatchlistItem> findByUserIdAndTmdbIdAndMediaType(UUID userId, String tmdbId, String mediaType);

    boolean existsByUserIdAndTmdbIdAndMediaType(UUID userId, String tmdbId, String mediaType);
}
