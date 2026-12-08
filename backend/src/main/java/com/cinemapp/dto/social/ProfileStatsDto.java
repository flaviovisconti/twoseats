package com.cinemapp.dto.social;

import java.util.List;

// Statistiche del profilo calcolate dal diario
public record ProfileStatsDto(
        long totalMinutes,              // ore di film viste (le serie non hanno una durata unica)
        List<NamedCount> topGenres,     // i 3 generi più visti
        List<MonthCount> lastMonths,    // visioni negli ultimi 6 mesi, dal più vecchio
        NamedCount topDirector) {       // il regista più visto (almeno 2 film), altrimenti null

    public record NamedCount(String name, long count) {
    }

    public record MonthCount(String month, String label, long count) {
    }
}
