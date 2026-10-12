package com.cinemapp.repository;

import com.cinemapp.dto.social.LogCount;
import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.PostLike;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface PostLikeRepository extends JpaRepository<PostLike, UUID> {

    Optional<PostLike> findByLogIdAndUserId(UUID logId, UUID userId);

    boolean existsByLogIdAndUserId(UUID logId, UUID userId);

    long countByLogId(UUID logId);

    // Numero di like per ciascun post, in una sola query
    @Query("SELECT new com.cinemapp.dto.social.LogCount(pl.log.id, COUNT(pl)) " +
           "FROM PostLike pl WHERE pl.log IN :logs GROUP BY pl.log.id")
    List<LogCount> countByLogs(@Param("logs") Collection<MovieLog> logs);

    // Tra i post indicati, quelli a cui l'utente ha messo like
    @Query("SELECT pl.log.id FROM PostLike pl WHERE pl.user.id = :userId AND pl.log IN :logs")
    List<UUID> findLikedLogIds(@Param("userId") UUID userId, @Param("logs") Collection<MovieLog> logs);

    @org.springframework.data.jpa.repository.Modifying
    @Query("DELETE FROM PostLike pl WHERE pl.log = :log")
    void deleteByLog(@Param("log") com.cinemapp.entity.MovieLog log);

    // Mi piace messi da un utente (per l'esportazione dei dati)
    @Query("SELECT pl FROM PostLike pl JOIN FETCH pl.log WHERE pl.user.id = :userId ORDER BY pl.createdAt")
    List<com.cinemapp.entity.PostLike> findByLiker(@Param("userId") java.util.UUID userId);
}
