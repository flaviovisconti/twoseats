package com.cinemapp.service;

import com.cinemapp.entity.MovieLog;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

// Quanto si somigliano i gusti di due persone, dai voti dati agli stessi titoli
public final class Compatibility {

    // Sotto questa soglia di titoli in comune la percentuale non direbbe niente
    public static final int MIN_COMMON = 3;
    private static final double MAX_GAP = 4.5; // voti da 0,5 a 5

    public record Result(Integer percent, int common) {
    }

    private Compatibility() {
    }

    // Per ogni titolo conta il voto più recente (i diari arrivano dal più recente)
    public static Map<String, Double> latestRatings(List<MovieLog> diary) {
        Map<String, Double> ratings = new LinkedHashMap<>();
        for (MovieLog log : diary) {
            if (log.getRating() == null || log.getRating() <= 0) continue;
            ratings.putIfAbsent(log.mediaTypeOrDefault() + ":" + log.getTmdbId(), log.getRating());
        }
        return ratings;
    }

    // Per ogni titolo in comune: 100% se il voto è uguale, 0% se è agli estremi opposti
    public static Result score(Map<String, Double> mine, Map<String, Double> theirs) {
        double sum = 0;
        int common = 0;
        for (Map.Entry<String, Double> e : mine.entrySet()) {
            Double other = theirs.get(e.getKey());
            if (other == null) continue;
            sum += 1 - Math.min(Math.abs(e.getValue() - other), MAX_GAP) / MAX_GAP;
            common++;
        }
        if (common < MIN_COMMON) return new Result(null, common);
        return new Result((int) Math.round(sum / common * 100), common);
    }
}
