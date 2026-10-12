package com.cinemapp.dto.match;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.UUID;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class RoomRequest {
    private UUID userId;     // ignorato: vale l'utente del token
    private String mediaType;  // "movie" o "tv"
    private String source;     // "popular" o "watchlists"
    private Integer genreId;
    private Integer providerId;
}