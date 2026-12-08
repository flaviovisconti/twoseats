package com.cinemapp.service;

import java.util.LinkedHashMap;
import java.util.Map;

// "Che serata è?": ogni umore corrisponde a un gruppo di generi TMDB.
// Nel formato di discover "|" vuol dire "oppure", "," vuol dire "e anche".
// Le serie hanno generi diversi dai film (niente horror o sentimentale): uso i più vicini
public final class Moods {

    private record Genres(String label, String movie, String tv) {
    }

    private static final Map<String, Genres> MOODS = new LinkedHashMap<>();

    static {
        MOODS.put("leggero", new Genres("Leggero", "35|10751|16", "35|10751|16"));        // commedia, famiglia, animazione
        MOODS.put("risate", new Genres("Da ridere", "35", "35"));                         // commedia
        MOODS.put("romantico", new Genres("Romantico", "10749", "18,35"));                // sentimentale; serie: dramedy
        MOODS.put("commovente", new Genres("Da piangere", "18|10749", "18"));             // dramma
        MOODS.put("horror", new Genres("Horror", "27", "9648,10765"));                    // horror; serie: mistero + soprannaturale
        MOODS.put("tensione", new Genres("Tensione", "53|80", "80|9648"));                // thriller, crime
        MOODS.put("giallo", new Genres("Giallo", "9648|80", "9648|80"));                  // mistero, crime
        MOODS.put("cervellotico", new Genres("Cervellotico", "9648|878", "9648|10765"));        // mistero, fantascienza
        MOODS.put("adrenalina", new Genres("Adrenalina", "28|12", "10759"));              // azione, avventura
        MOODS.put("fantastico", new Genres("Altri mondi", "878|14", "10765"));            // fantascienza, fantasy
        MOODS.put("famiglia", new Genres("In famiglia", "10751|16", "10751|10762|16"));   // famiglia, animazione, bambini
        MOODS.put("storia", new Genres("Storie vere e guerra", "36|10752", "10768"));     // storia, guerra
        MOODS.put("documentario", new Genres("Documentari", "99", "99"));
    }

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
