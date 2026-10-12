package com.cinemapp.dto.notification;

import java.time.LocalDateTime;
import java.util.UUID;

// type: LIKE, COMMENT, FOLLOW, AVAILABLE, NEW_SEASON, MATCH_PICK.
// actorId/actorUsername null per gli avvisi di Cinemapp; detail = piattaforma o stagione
public record NotificationDto(UUID id, String type, UUID actorId, String actorUsername,
                              String tmdbId, String mediaType, String movieTitle,
                              UUID logId, String detail, Double rating,
                              boolean read, LocalDateTime createdAt) {
}
