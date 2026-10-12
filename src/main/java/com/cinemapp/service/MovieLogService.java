package com.cinemapp.service;

import com.cinemapp.dto.log.*;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.Review;
import com.cinemapp.entity.User;
import com.cinemapp.repository.MovieLogRepository;
import com.cinemapp.repository.ReviewRepository;
import com.cinemapp.repository.UserRepository;
import jakarta.persistence.EntityNotFoundException;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class MovieLogService {
    
    private final MovieLogRepository movieLogRepository;
    private final ReviewRepository reviewRepository;
    private final UserRepository userRepository;
    private final TmdbService tmdbService;

    @Transactional
    public MovieLogResponse createLog(CreateMovieLogRequest request) {
        User user = userRepository.findById(request.getUserId())
                .orElseThrow(() -> new EntityNotFoundException("User not found: " + request.getUserId()));
        
        MovieLog log = MovieLog.builder()
                .user(user)
                .tmdbId(request.getTmdbId())
                .watchDate(request.getWatchDate())
                .rating(request.getRating())
                .isRewatch(request.getIsRewatch())
                .build();

        TmdbMovieDto movie = tmdbService.findMovieSafely(request.getTmdbId());
        if (movie != null) {
            log.setMovieTitle(movie.getTitle());
            log.setPosterPath(movie.getPosterPath());
        }
        
        MovieLog saved = movieLogRepository.save(log);
        return toResponse(saved);
    }

    @Transactional
    public ReviewResponse addReview(UUID logId, CreateReviewRequest request) {
        MovieLog log = movieLogRepository.findById(logId)
                .orElseThrow(() -> new EntityNotFoundException("MovieLog not found: " + logId));
        
        Review review = Review.builder()
                .log(log)
                .text(request.getText())
                .hasSpoilers(request.getHasSpoilers())
                .build();
        
        Review saved = reviewRepository.save(review);
        return toReviewResponse(saved);
    }

    @Transactional(readOnly = true)
    public List<MovieLogResponse> getLogsByUser(UUID userId) {
        return movieLogRepository.findByUserId(userId).stream()
                .map(this::toResponse)
                .collect(Collectors.toList());
    }

    private MovieLogResponse toResponse(MovieLog log) {
        return MovieLogResponse.builder()
                .id(log.getId())
                .userId(log.getUser().getId())
                .tmdbId(log.getTmdbId())
                .watchDate(log.getWatchDate())
                .rating(log.getRating())
                .isRewatch(log.getIsRewatch())
                .build();
    }

    private ReviewResponse toReviewResponse(Review review) {
        return ReviewResponse.builder()
                .id(review.getId())
                .logId(review.getLog().getId())
                .text(review.getText())
                .hasSpoilers(review.getHasSpoilers())
                .build();
    }
}