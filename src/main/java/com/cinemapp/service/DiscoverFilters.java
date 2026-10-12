package com.cinemapp.service;

// Filtri per la ricerca di TMDB (discover). I campi null non filtrano.
// genres e providers usano il formato di TMDB: "28|35" = l'uno oppure l'altro
public record DiscoverFilters(String genres, String providers, Integer maxRuntime, int minVotes) {

    public static DiscoverFilters none() {
        return new DiscoverFilters(null, null, null, 50);
    }

    public DiscoverFilters withGenres(String value) {
        return new DiscoverFilters(value, providers, maxRuntime, minVotes);
    }

    public DiscoverFilters withProviders(String value) {
        return new DiscoverFilters(genres, value, maxRuntime, minVotes);
    }

    public DiscoverFilters withMaxRuntime(Integer value) {
        return new DiscoverFilters(genres, providers, value, minVotes);
    }

    public DiscoverFilters withMinVotes(int value) {
        return new DiscoverFilters(genres, providers, maxRuntime, value);
    }

    public boolean isFiltered() {
        return genres != null || providers != null || maxRuntime != null;
    }
}
