package com.cinemapp.service;

// Filtri per la ricerca di TMDB (discover). I campi null non filtrano.
// genres e providers usano il formato di TMDB: "28|35" = l'uno oppure l'altro.
// fromYear/toYear: anni di uscita compresi
public record DiscoverFilters(String genres, String providers, Integer maxRuntime, int minVotes,
                              Double minRating, Integer fromYear, Integer toYear) {

    public static DiscoverFilters none() {
        return new DiscoverFilters(null, null, null, 50, null, null, null);
    }

    public DiscoverFilters withGenres(String value) {
        return new DiscoverFilters(value, providers, maxRuntime, minVotes, minRating, fromYear, toYear);
    }

    public DiscoverFilters withProviders(String value) {
        return new DiscoverFilters(genres, value, maxRuntime, minVotes, minRating, fromYear, toYear);
    }

    public DiscoverFilters withMaxRuntime(Integer value) {
        return new DiscoverFilters(genres, providers, value, minVotes, minRating, fromYear, toYear);
    }

    public DiscoverFilters withMinVotes(int value) {
        return new DiscoverFilters(genres, providers, maxRuntime, value, minRating, fromYear, toYear);
    }

    public DiscoverFilters withMinRating(Double value) {
        return new DiscoverFilters(genres, providers, maxRuntime, minVotes, value, fromYear, toYear);
    }

    public DiscoverFilters withYears(Integer from, Integer to) {
        return new DiscoverFilters(genres, providers, maxRuntime, minVotes, minRating, from, to);
    }

    public boolean isFiltered() {
        return genres != null || providers != null || maxRuntime != null
                || minRating != null || fromYear != null || toYear != null;
    }
}
