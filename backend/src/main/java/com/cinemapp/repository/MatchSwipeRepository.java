package com.cinemapp.repository;

import com.cinemapp.dto.match.LikeCount;
import com.cinemapp.entity.MatchSwipe;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface MatchSwipeRepository extends JpaRepository<MatchSwipe, UUID> {

    // Il voto di un utente su un titolo in un certo round (i voti senza round valgono come round 1)
    @Query("SELECT s FROM MatchSwipe s WHERE s.session.id = :sessionId AND s.user.id = :userId " +
           "AND s.tmdbId = :tmdbId AND (s.round = :round OR (:round = 1 AND s.round IS NULL))")
    Optional<MatchSwipe> findVote(@Param("sessionId") UUID sessionId, @Param("userId") UUID userId,
                                  @Param("tmdbId") String tmdbId, @Param("round") int round);

    // Per ogni titolo del round, quante delle persone indicate hanno messo Mi piace
    @Query("SELECT new com.cinemapp.dto.match.LikeCount(s.tmdbId, COUNT(DISTINCT s.user.id)) " +
           "FROM MatchSwipe s WHERE s.session.id = :sessionId AND s.isLiked = true " +
           "AND s.user.id IN :userIds " +
           "AND (s.round = :round OR (:round = 1 AND s.round IS NULL)) " +
           "GROUP BY s.tmdbId")
    List<LikeCount> countLikes(@Param("sessionId") UUID sessionId,
                               @Param("userIds") Collection<UUID> userIds,
                               @Param("round") int round);
}
