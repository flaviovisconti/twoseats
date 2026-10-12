package com.cinemapp.controller;

import com.cinemapp.dto.social.CommentDto;
import com.cinemapp.dto.social.CreateCommentRequest;
import com.cinemapp.dto.social.CreateLogPostRequest;
import com.cinemapp.dto.social.FeedPostDto;
import com.cinemapp.dto.social.LikeRequest;
import com.cinemapp.dto.social.LikeResponse;
import com.cinemapp.dto.social.UserProfileDto;
import com.cinemapp.service.SocialService;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequiredArgsConstructor
public class SocialController {

    private final SocialService socialService;

    // userId è opzionale: se presente, ogni post riporta anche likedByMe
    @GetMapping("/api/social/feed")
    public ResponseEntity<List<FeedPostDto>> getFeed(@RequestParam(required = false) UUID userId) {
        return ResponseEntity.ok(socialService.getFeed(userId));
    }

    // Recensioni mostrate nella scheda di un film o di una serie
    @GetMapping("/api/social/media/{type}/{tmdb_id}/reviews")
    public ResponseEntity<List<FeedPostDto>> getMediaReviews(
            @PathVariable("type") String type,
            @PathVariable("tmdb_id") String tmdbId,
            @RequestParam(required = false) UUID viewerId) {
        return ResponseEntity.ok(socialService.getMediaReviews(type, tmdbId, viewerId));
    }

    // viewerId è opzionale: se presente, ogni post riporta anche likedByMe
    @GetMapping("/api/social/users/{user_id}/profile")
    public ResponseEntity<UserProfileDto> getUserProfile(
            @PathVariable("user_id") UUID userId,
            @RequestParam(required = false) UUID viewerId) {
        return ResponseEntity.ok(socialService.getUserProfile(userId, viewerId));
    }

    @PostMapping("/api/social/log")
    public ResponseEntity<Void> createLogPost(@RequestBody CreateLogPostRequest request) {
        socialService.createLogPost(request);
        return ResponseEntity.status(HttpStatus.CREATED).build();
    }

    @PostMapping("/api/social/posts/{log_id}/like")
    public ResponseEntity<LikeResponse> likePost(
            @PathVariable("log_id") UUID logId,
            @RequestBody LikeRequest request) {
        try {
            return ResponseEntity.ok(socialService.likePost(logId, request.getUserId()));
        } catch (DataIntegrityViolationException e) {
            // Doppio tap quasi simultaneo: il like esiste già, restituiamo lo stato attuale
            return ResponseEntity.ok(socialService.getLikeStatus(logId, request.getUserId()));
        }
    }

    @DeleteMapping("/api/social/posts/{log_id}/like")
    public ResponseEntity<LikeResponse> unlikePost(
            @PathVariable("log_id") UUID logId,
            @RequestParam UUID userId) {
        return ResponseEntity.ok(socialService.unlikePost(logId, userId));
    }

    @GetMapping("/api/social/posts/{log_id}/comments")
    public ResponseEntity<List<CommentDto>> getComments(@PathVariable("log_id") UUID logId) {
        return ResponseEntity.ok(socialService.getComments(logId));
    }

    @PostMapping("/api/social/posts/{log_id}/comments")
    public ResponseEntity<CommentDto> addComment(
            @PathVariable("log_id") UUID logId,
            @RequestBody CreateCommentRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED).body(socialService.addComment(logId, request));
    }

    @DeleteMapping("/api/social/comments/{comment_id}")
    public ResponseEntity<Void> deleteComment(
            @PathVariable("comment_id") UUID commentId,
            @RequestParam UUID userId) {
        socialService.deleteComment(commentId, userId);
        return ResponseEntity.noContent().build();
    }
}
