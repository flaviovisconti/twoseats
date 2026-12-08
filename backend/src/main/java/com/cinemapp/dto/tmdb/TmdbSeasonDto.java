package com.cinemapp.dto.tmdb;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonProperty;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

// Stagione o episodio di una serie TV (TMDB usa campi simili per entrambi)
@JsonIgnoreProperties(ignoreUnknown = true)
@Data
@NoArgsConstructor
@AllArgsConstructor
public class TmdbSeasonDto {
    private String name;

    @JsonProperty("season_number")
    private Integer seasonNumber;

    @JsonProperty("episode_count")
    private Integer episodeCount;   // solo nelle stagioni

    @JsonProperty("episode_number")
    private Integer episodeNumber;  // solo negli episodi

    @JsonProperty("air_date")
    private String airDate;
}
