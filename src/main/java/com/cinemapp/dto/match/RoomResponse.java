package com.cinemapp.dto.match;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;
import java.util.UUID;

// Stato della stanza: chi c'è, chi ha finito il round, impostazioni scelte
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class RoomResponse {
    private String roomCode;
    private String status;      // WAITING, ACTIVE, COMPLETED
    private String mediaType;   // "movie" o "tv"
    private String source;      // "popular" o "watchlists"
    private UUID hostId;
    private Integer round;
    private String description; // impostazioni in breve, es. "Film · Leggero · Fino a 2 h"
    private List<MemberDto> members;

    public record MemberDto(UUID userId, String username, boolean host, boolean finished) {
    }
}
