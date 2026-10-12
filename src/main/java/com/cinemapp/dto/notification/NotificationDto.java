package com.cinemapp.dto.notification;

import java.time.LocalDateTime;
import java.util.UUID;

// type: "LIKE", "COMMENT", "FOLLOW". tmdbId/mediaType/movieTitle solo per Mi piace e commenti
public record NotificationDto(UUID id, String type, UUID actorId, String actorUsername,
                              String tmdbId, String mediaType, String movieTitle,
                              boolean read, LocalDateTime createdAt) {
}
