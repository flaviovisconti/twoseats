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
public class MatchSwipeRequest {
    private String roomCode;
    private UUID userId;
    private String tmdbId;
    private Boolean isLiked;
}