package com.cinemapp.dto.social;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;
import java.util.UUID;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class CreateLogPostRequest {
    private UUID userId;
    private String tmdbId;
    private String mediaType; // "movie" (predefinito) o "tv"
    private LocalDate watchDate;
    private Double rating;
    private Boolean isRewatch;
    private String text;
    private Boolean hasSpoilers;
}