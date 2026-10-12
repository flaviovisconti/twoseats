package com.cinemapp.repository;

import com.cinemapp.entity.MatchSwipe;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface MatchSwipeRepository extends JpaRepository<MatchSwipe, UUID> {

    List<MatchSwipe> findBySessionId(UUID sessionId);

    Optional<MatchSwipe> findBySessionIdAndUserIdAndTmdbId(UUID sessionId, UUID userId, String tmdbId);

    @Query("SELECT DISTINCT s1.tmdbId FROM MatchSwipe s1 " +
           "WHERE s1.session.id = :sessionId AND s1.user.id = :user1Id AND s1.isLiked = true " +
           "AND s1.tmdbId IN (" +
           "   SELECT s2.tmdbId FROM MatchSwipe s2 " +
           "   WHERE s2.session.id = :sessionId AND s2.user.id = :user2Id AND s2.isLiked = true" +
           ")")
    List<String> findMutualLikes(
            @Param("sessionId") UUID sessionId,
            @Param("user1Id") UUID user1Id,
            @Param("user2Id") UUID user2Id);
}