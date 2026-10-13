package com.cinemapp.controller;

import com.cinemapp.dto.social.CommentDto;
import com.cinemapp.dto.social.CreateCommentRequest;
import com.cinemapp.dto.social.CreateLogPostRequest;
import com.cinemapp.dto.social.FeedPostDto;
import com.cinemapp.dto.social.FriendsFeedDto;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.RequestParam;
import java.time.LocalDateTime;
import com.cinemapp.dto.social.LikeResponse;
import com.cinemapp.dto.social.UpdateLogRequest;
import com.cinemapp.dto.social.UserProfileDto;
import com.cinemapp.dto.social.YearRecapDto;
import org.springframework.web.bind.annotation.PutMapping;
import com.cinemapp.service.SocialService;
import com.cinemapp.security.AuthFilter;
import org.springframework.web.bind.annotation.RequestAttribute;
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

    // Recensioni mostrate nella scheda di un film o di una serie
    @GetMapping("/api/social/media/{type}/{tmdb_id}/reviews")
    public ResponseEntity<List<FeedPostDto>> getMediaReviews(
            @PathVariable("type") String type,
            @PathVariable("tmdb_id") String tmdbId,
            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(socialService.getMediaReviews(type, tmdbId, me));
    }

    // Feed "Amici" del proprio profilo; before = createdAt dell'ultima visione già caricata
    @GetMapping("/api/social/feed")
    public ResponseEntity<FriendsFeedDto> getFriendsFeed(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) LocalDateTime before,
            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(socialService.getFriendsFeed(me, before));
    }

    // viewerId è opzionale: se presente, ogni post riporta anche likedByMe
    @GetMapping("/api/social/users/{user_id}/profile")
    public ResponseEntity<UserProfileDto> getUserProfile(
            @PathVariable("user_id") UUID userId,
            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(socialService.getUserProfile(userId, me));
    }

    @PostMapping("/api/social/log")
    public ResponseEntity<Void> createLogPost(
            @RequestBody CreateLogPostRequest request,
            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        // L'autore è sempre l'utente del token, qualunque userId mandi l'app
        request.setUserId(me);
        socialService.createLogPost(request);
        return ResponseEntity.status(HttpStatus.CREATED).build();
    }

    @PutMapping("/api/social/log/{log_id}")
    public ResponseEntity<Void> updateLog(
            @PathVariable("log_id") UUID logId,
            @RequestBody UpdateLogRequest request,
            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        socialService.updateLog(logId, me, request);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/api/social/log/{log_id}")
    public ResponseEntity<Void> deleteLog(
            @PathVariable("log_id") UUID logId,
            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        socialService.deleteLog(logId, me);
        return ResponseEntity.noContent().build();
    }

    // Il riepilogo di un anno (predefinito: quello in corso)
    @GetMapping("/api/social/users/{user_id}/recap")
    public ResponseEntity<YearRecapDto> getYearRecap(
            @PathVariable("user_id") UUID userId,
            @RequestParam(required = false) Integer year) {
        int y = year != null ? year : java.time.Year.now().getValue();
        return ResponseEntity.ok(socialService.getYearRecap(userId, y));
    }

    @PostMapping("/api/social/posts/{log_id}/like")
    public ResponseEntity<LikeResponse> likePost(
            @PathVariable("log_id") UUID logId,
            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        try {
            return ResponseEntity.ok(socialService.likePost(logId, me));
        } catch (DataIntegrityViolationException e) {
            // Doppio tap quasi simultaneo: il like esiste già, restituiamo lo stato attuale
            return ResponseEntity.ok(socialService.getLikeStatus(logId, me));
        }
    }

    @DeleteMapping("/api/social/posts/{log_id}/like")
    public ResponseEntity<LikeResponse> unlikePost(
            @PathVariable("log_id") UUID logId,
            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(socialService.unlikePost(logId, me));
    }

    @GetMapping("/api/social/posts/{log_id}/comments")
    public ResponseEntity<List<CommentDto>> getComments(@PathVariable("log_id") UUID logId,
                                                        @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(socialService.getComments(logId, me));
    }

    @PostMapping("/api/social/posts/{log_id}/comments")
    public ResponseEntity<CommentDto> addComment(
            @PathVariable("log_id") UUID logId,
            @RequestBody CreateCommentRequest request,
            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        request.setUserId(me);
        return ResponseEntity.status(HttpStatus.CREATED).body(socialService.addComment(logId, request));
    }

    @DeleteMapping("/api/social/comments/{comment_id}")
    public ResponseEntity<Void> deleteComment(
            @PathVariable("comment_id") UUID commentId,
            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        socialService.deleteComment(commentId, me);
        return ResponseEntity.noContent().build();
    }
}
