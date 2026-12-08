package com.cinemapp.dto.tmdb;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.util.List;

@JsonIgnoreProperties(ignoreUnknown = true)
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class TmdbSearchResponseDto {
    private Integer page;
    private List<TmdbMovieDto> results;
    
    @com.fasterxml.jackson.annotation.JsonProperty("total_pages")
    private Integer totalPages;
    
    @com.fasterxml.jackson.annotation.JsonProperty("total_results")
    private Integer totalResults;
}