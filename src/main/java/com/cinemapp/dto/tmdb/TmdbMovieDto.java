package com.cinemapp.dto.tmdb;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonProperty;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@JsonIgnoreProperties(ignoreUnknown = true)
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class TmdbMovieDto {
    private Long id;
    private String title;
    
    @JsonProperty("poster_path")
    private String posterPath;
    
    private String overview;
    
    @JsonProperty("release_date")
    private String releaseDate;
    
    @JsonProperty("vote_average")
    private Double voteAverage;

    // Campi delle serie TV (TMDB usa nomi diversi dai film)
    private String name;

    @JsonProperty("first_air_date")
    private String firstAirDate;

    // Presente nelle liste miste (trending/all, search/multi): "movie", "tv" o "person"
    @JsonProperty("media_type")
    private String mediaType;

    @JsonProperty("genre_ids")
    private java.util.List<Integer> genreIds;

    // Solo nella scheda completa (non nelle liste)
    private java.util.List<TmdbNamedDto> genres;
    private Integer runtime; // minuti, solo film

    @JsonProperty("episode_run_time")
    private java.util.List<Integer> episodeRunTime;

    @JsonProperty("created_by")
    private java.util.List<TmdbNamedDto> createdBy; // ideatori, solo serie TV

    @JsonProperty("vote_count")
    private Integer voteCount;

    // Solo nella scheda completa di una serie TV
    private java.util.List<TmdbSeasonDto> seasons;

    @JsonProperty("last_episode_to_air")
    private TmdbSeasonDto lastEpisodeToAir;
}