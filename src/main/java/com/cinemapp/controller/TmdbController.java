package com.cinemapp.controller;

import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.dto.tmdb.TmdbSearchResponseDto;
import com.cinemapp.service.TmdbService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequiredArgsConstructor
public class TmdbController {

    private final TmdbService tmdbService;

    @GetMapping("/api/movies/search")
    public ResponseEntity<TmdbSearchResponseDto> searchMovies(@RequestParam String query) {
        return ResponseEntity.ok(tmdbService.searchMoviesByTitle(query));
    }

    @GetMapping("/api/movies/{movie_id}")
    public ResponseEntity<TmdbMovieDto> getMovieDetails(@PathVariable("movie_id") Long movieId) {
        return ResponseEntity.ok(tmdbService.getMovieDetails(movieId));
    }
}