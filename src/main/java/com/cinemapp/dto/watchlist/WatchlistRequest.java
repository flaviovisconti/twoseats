package com.cinemapp.dto.watchlist;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.UUID;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class WatchlistRequest {
    private UUID userId;
    private String tmdbId;
    private String mediaType; // "movie" o "tv"
}
