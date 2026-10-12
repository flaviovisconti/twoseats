package com.cinemapp.controller;

import com.cinemapp.dto.log.*;
import com.cinemapp.service.MovieLogService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.util.List;
import java.util.UUID;

@RestController
@RequiredArgsConstructor
public class MovieLogController {
    
    private final MovieLogService movieLogService;

    @PostMapping("/api/logs")
    public ResponseEntity<MovieLogResponse> createLog(@RequestBody CreateMovieLogRequest request) {
        MovieLogResponse response = movieLogService.createLog(request);
        return ResponseEntity.status(HttpStatus.CREATED).body(response);
    }

    @PostMapping("/api/logs/{log_id}/reviews")
    public ResponseEntity<ReviewResponse> addReview(
            @PathVariable("log_id") UUID logId,
            @RequestBody CreateReviewRequest request) {
        ReviewResponse response = movieLogService.addReview(logId, request);
        return ResponseEntity.status(HttpStatus.CREATED).body(response);
    }

    @GetMapping("/api/users/{user_id}/logs")
    public ResponseEntity<List<MovieLogResponse>> getUserLogs(@PathVariable("user_id") UUID userId) {
        return ResponseEntity.ok(movieLogService.getLogsByUser(userId));
    }
}