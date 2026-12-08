package com.cinemapp.dto.match;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class RoomRequest {
    private String mediaType;    // "movie" o "tv"
    private String source;       // "popular" o "watchlists"
    private Integer genreId;
    private Integer providerId;
    private String mood;         // "leggero", "commovente", "tensione", "cervellotico", "adrenalina"
    private Integer maxRuntime;  // minuti
    private Boolean ourServices; // solo titoli negli abbonamenti di chi è nella stanza
}
