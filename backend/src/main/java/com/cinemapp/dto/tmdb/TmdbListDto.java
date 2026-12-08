package com.cinemapp.dto.tmdb;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;
import java.util.Map;

// Risposte TMDB fatte di liste "con nome": generi, troupe, piattaforme
@JsonIgnoreProperties(ignoreUnknown = true)
@Data
@NoArgsConstructor
public class TmdbListDto {
    private List<TmdbNamedDto> genres;  // /genre/{type}/list
    private List<TmdbNamedDto> crew;    // /movie/{id}/credits
    private List<TmdbNamedDto> results; // /watch/providers/{type}

    @JsonIgnoreProperties(ignoreUnknown = true)
    @Data
    @NoArgsConstructor
    public static class CountryProviders {
        private String link;
        private List<TmdbNamedDto> flatrate; // in abbonamento
        private List<TmdbNamedDto> rent;     // a noleggio
        private List<TmdbNamedDto> buy;      // in acquisto
    }

    // /{type}/{id}/watch/providers: un blocco per paese ("IT", "US", ...)
    @JsonIgnoreProperties(ignoreUnknown = true)
    @Data
    @NoArgsConstructor
    public static class ProvidersByCountry {
        private Map<String, CountryProviders> results;
    }
}
