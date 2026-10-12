package com.cinemapp.dto.media;

import com.cinemapp.dto.tmdb.TmdbMovieDto;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

// Un film o una serie TV in forma unica per l'app (TMDB usa campi diversi per i due casi)
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class MediaDto {
    private String id;
    private String mediaType; // "movie" o "tv"
    private String title;
    private String posterPath;
    private String overview;
    private String releaseDate;
    private Double voteAverage;

    public static MediaDto from(TmdbMovieDto tmdb, String mediaType) {
        boolean isTv = "tv".equals(mediaType);
        return MediaDto.builder()
                .id(String.valueOf(tmdb.getId()))
                .mediaType(isTv ? "tv" : "movie")
                .title(isTv ? tmdb.getName() : tmdb.getTitle())
                .posterPath(tmdb.getPosterPath())
                .overview(tmdb.getOverview())
                .releaseDate(isTv ? tmdb.getFirstAirDate() : tmdb.getReleaseDate())
                .voteAverage(tmdb.getVoteAverage())
                .build();
    }

    // Chiave unica: film e serie TV possono avere lo stesso id numerico
    public String key() {
        return mediaType + ":" + id;
    }
}
