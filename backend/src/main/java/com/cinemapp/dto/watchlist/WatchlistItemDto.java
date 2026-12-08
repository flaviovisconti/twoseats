package com.cinemapp.dto.watchlist;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class WatchlistItemDto {
    private String tmdbId;
    private String mediaType;
    private String title;
    private String posterPath;
    private LocalDateTime addedAt;
}
