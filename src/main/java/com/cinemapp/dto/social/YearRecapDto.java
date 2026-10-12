package com.cinemapp.dto.social;

import java.util.List;

// Il riepilogo di un anno di visioni, da scorrere e condividere
public record YearRecapDto(
        int year,
        String username,
        int titles,                         // visioni registrate
        int films,                          // film diversi
        int series,                         // serie diverse
        long totalMinutes,                  // durata dei film visti
        Double averageRating,
        int reviews,                        // visioni con recensione scritta
        int fromMatch,                      // titoli scelti insieme nel Match
        List<ProfileStatsDto.NamedCount> topGenres,
        ProfileStatsDto.NamedCount topDirector,
        ProfileStatsDto.MonthCount busiestMonth,
        List<RecapTitle> topRated,          // i voti più alti dell'anno
        RecapTitle first) {                 // la prima visione dell'anno

    public record RecapTitle(String tmdbId, String mediaType, String title, String posterPath,
                             Double rating, String watchDate) {
    }
}
