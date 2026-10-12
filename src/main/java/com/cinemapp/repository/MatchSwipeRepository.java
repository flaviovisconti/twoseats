package com.cinemapp.repository;

import com.cinemapp.entity.MatchSwipe;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface MatchSwipeRepository extends JpaRepository<MatchSwipe, UUID> {

    // Il voto di un utente su un titolo in un certo round (i voti senza round valgono come round 1)
    @Query("SELECT s FROM MatchSwipe s WHERE s.session.id = :sessionId AND s.user.id = :userId " +
           "AND s.tmdbId = :tmdbId AND (s.round = :round OR (:round = 1 AND s.round IS NULL))")
    Optional<MatchSwipe> findVote(@Param("sessionId") UUID sessionId, @Param("userId") UUID userId,
                                  @Param("tmdbId") String tmdbId, @Param("round") int round);

    // Titoli piaciuti a entrambi in un round
    @Query("SELECT DISTINCT s1.tmdbId FROM MatchSwipe s1 " +
           "WHERE s1.session.id = :sessionId AND s1.user.id = :user1Id AND s1.isLiked = true " +
           "AND (s1.round = :round OR (:round = 1 AND s1.round IS NULL)) " +
           "AND s1.tmdbId IN (" +
           "   SELECT s2.tmdbId FROM MatchSwipe s2 " +
           "   WHERE s2.session.id = :sessionId AND s2.user.id = :user2Id AND s2.isLiked = true " +
           "   AND (s2.round = :round OR (:round = 1 AND s2.round IS NULL))" +
           ")")
    List<String> findMutualLikes(
            @Param("sessionId") UUID sessionId,
            @Param("user1Id") UUID user1Id,
            @Param("user2Id") UUID user2Id,
            @Param("round") int round);
}
