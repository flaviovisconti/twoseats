package com.cinemapp.dto.log;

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
public class MovieLogResponse {
    private UUID id;
    private UUID userId;
    private String tmdbId;
    private LocalDate watchDate;
    private Double rating;
    private Boolean isRewatch;
}