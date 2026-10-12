package com.cinemapp.service;

import java.util.Map;

// "Che serata è?": ogni umore corrisponde a un gruppo di generi TMDB.
// Nel formato di discover "|" vuol dire "oppure": basta uno dei generi
public final class Moods {

    private record Genres(String label, String movie, String tv) {
    }

    private static final Map<String, Genres> MOODS = Map.of(
            "leggero", new Genres("Leggero", "35|10751|16", "35|10751|16"),   // commedia, famiglia, animazione
            "commovente", new Genres("Da piangere", "18|10749", "18"),        // dramma, sentimentale
            "tensione", new Genres("Tensione", "53|27|80", "80|9648"),        // thriller, horror, crime
            "cervellotico", new Genres("Cervellotico", "9648|878", "9648|10765"), // mistero, fantascienza
            "adrenalina", new Genres("Adrenalina", "28|12", "10759"));        // azione, avventura

    private Moods() {
    }

    public static boolean isValid(String mood) {
        return mood != null && MOODS.containsKey(mood);
    }

    public static String label(String mood) {
        Genres g = mood == null ? null : MOODS.get(mood);
        return g == null ? null : g.label();
    }

    // Generi per discover, oppure null se l'umore non esiste
    public static String genres(String mood, String mediaType) {
        Genres g = mood == null ? null : MOODS.get(mood);
        if (g == null) return null;
        return "tv".equals(mediaType) ? g.tv() : g.movie();
    }
}
