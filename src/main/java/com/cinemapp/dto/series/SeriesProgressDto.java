package com.cinemapp.dto.series;

import java.util.List;

// Stagioni già uscite di una serie e fin dove è arrivato l'utente.
// last* null = non ha ancora segnato niente; next* null = in pari con le uscite
public record SeriesProgressDto(List<SeasonDto> seasons,
                                Integer lastSeason, Integer lastEpisode,
                                Integer nextSeason, Integer nextEpisode) {

    // episodes = episodi già usciti
    public record SeasonDto(int number, String name, int episodes) {
    }
}
