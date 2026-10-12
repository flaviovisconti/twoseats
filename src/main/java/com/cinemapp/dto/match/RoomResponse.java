package com.cinemapp.dto.match;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class RoomResponse {
    private String roomCode;
    private String status;
    private String mediaType; // "movie" o "tv"
    private String source;    // "popular" o "watchlists"
}