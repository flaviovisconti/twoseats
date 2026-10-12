package com.cinemapp.dto.match;

// Quante persone hanno messo Mi piace a un titolo in un round
public record LikeCount(String tmdbId, Long likes) {
}
