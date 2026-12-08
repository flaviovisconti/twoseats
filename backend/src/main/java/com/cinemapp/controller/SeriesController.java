package com.cinemapp.controller;

import com.cinemapp.dto.series.ProgressRequest;
import com.cinemapp.dto.series.SeriesProgressDto;
import com.cinemapp.security.AuthFilter;
import com.cinemapp.service.SeriesService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.UUID;

// Avanzamento nelle serie TV dell'utente del token
@RestController
@RequiredArgsConstructor
public class SeriesController {

    private final SeriesService seriesService;

    @GetMapping("/api/series/{tmdb_id}/progress")
    public ResponseEntity<SeriesProgressDto> get(@PathVariable("tmdb_id") String tmdbId,
                                                 @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(seriesService.get(me, tmdbId));
    }

    @PutMapping("/api/series/{tmdb_id}/progress")
    public ResponseEntity<SeriesProgressDto> save(@PathVariable("tmdb_id") String tmdbId,
                                                  @RequestBody ProgressRequest request,
                                                  @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        if (request.season() == null || request.episode() == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Indica stagione ed episodio");
        }
        return ResponseEntity.ok(seriesService.save(me, tmdbId, request.season(), request.episode()));
    }

    @DeleteMapping("/api/series/{tmdb_id}/progress")
    public ResponseEntity<Void> delete(@PathVariable("tmdb_id") String tmdbId,
                                       @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        seriesService.delete(me, tmdbId);
        return ResponseEntity.noContent().build();
    }
}
