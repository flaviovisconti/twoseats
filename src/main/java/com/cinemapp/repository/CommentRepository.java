package com.cinemapp.repository;

import com.cinemapp.dto.social.LogCount;
import com.cinemapp.entity.Comment;
import com.cinemapp.entity.MovieLog;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface CommentRepository extends JpaRepository<Comment, UUID> {

    // Commenti di un post in ordine cronologico, con l'autore già caricato
    @Query("SELECT c FROM Comment c JOIN FETCH c.user WHERE c.log.id = :logId ORDER BY c.createdAt ASC")
    List<Comment> findByLogIdWithUser(@Param("logId") UUID logId);

    // Numero di commenti per ciascun post, in una sola query
    @Query("SELECT new com.cinemapp.dto.social.LogCount(c.log.id, COUNT(c)) " +
           "FROM Comment c WHERE c.log IN :logs GROUP BY c.log.id")
    List<LogCount> countByLogs(@Param("logs") Collection<MovieLog> logs);

    @org.springframework.data.jpa.repository.Modifying
    @Query("DELETE FROM Comment c WHERE c.log = :log")
    void deleteByLog(@Param("log") com.cinemapp.entity.MovieLog log);

    // Commenti scritti da un utente (per l'esportazione dei dati)
    @Query("SELECT c FROM Comment c JOIN FETCH c.log WHERE c.user.id = :userId ORDER BY c.createdAt")
    List<Comment> findByAuthor(@Param("userId") java.util.UUID userId);
}
