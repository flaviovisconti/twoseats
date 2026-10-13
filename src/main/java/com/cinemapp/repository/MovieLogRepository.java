package com.cinemapp.repository;

import com.cinemapp.dto.home.CommunityPick;
import com.cinemapp.entity.MovieLog;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

public interface MovieLogRepository extends JpaRepository<MovieLog, UUID> {
    List<MovieLog> findByUserId(UUID userId);

    // Feed globale: prima i post più recenti; i vecchi log senza createdAt finiscono in fondo.
    // JOIN FETCH carica l'utente nella stessa query (niente query extra per lo username)
    @Query("SELECT l FROM MovieLog l JOIN FETCH l.user " +
           "ORDER BY l.createdAt DESC NULLS LAST, l.watchDate DESC NULLS LAST")
    List<MovieLog> findFeed();

    // Diario di un singolo utente, stesso ordinamento del feed
    @Query("SELECT l FROM MovieLog l JOIN FETCH l.user WHERE l.user.id = :userId " +
           "ORDER BY l.createdAt DESC NULLS LAST, l.watchDate DESC NULLS LAST")
    List<MovieLog> findDiaryByUserId(@Param("userId") UUID userId);

    // Ultimi titoli registrati da un gruppo di utenti (le persone che segui)
    @Query("SELECT l FROM MovieLog l WHERE l.user.id IN :userIds AND l.createdAt >= :since " +
           "AND l.posterPath IS NOT NULL ORDER BY l.createdAt DESC")
    List<MovieLog> findRecentByUsers(@Param("userIds") java.util.Collection<UUID> userIds,
                                     @Param("since") LocalDateTime since, Pageable pageable);

    // Feed "Amici": visioni votate delle persone che segui, dalla più recente, una pagina alla volta
    // (before = data dell'ultima visione già mostrata)
    @Query("SELECT l FROM MovieLog l JOIN FETCH l.user WHERE l.user.id IN :userIds " +
           "AND l.rating IS NOT NULL AND l.createdAt < :before ORDER BY l.createdAt DESC")
    List<MovieLog> findFriendsFeed(@Param("userIds") java.util.Collection<UUID> userIds,
                                   @Param("before") LocalDateTime before, Pageable pageable);

    // Recensioni di un titolo, dalla più recente. I vecchi log senza tipo valgono come film
    @Query("SELECT l FROM MovieLog l JOIN FETCH l.user WHERE l.tmdbId = :tmdbId " +
           "AND (l.mediaType = :mediaType OR (:mediaType = 'movie' AND l.mediaType IS NULL)) " +
           "ORDER BY l.createdAt DESC NULLS LAST, l.watchDate DESC NULLS LAST")
    List<MovieLog> findByMedia(@Param("tmdbId") String tmdbId, @Param("mediaType") String mediaType);

    // I titoli registrati più spesso dagli utenti di TwoSeats a partire da una data
    @Query("SELECT new com.cinemapp.dto.home.CommunityPick(l.tmdbId, COALESCE(l.mediaType, 'movie'), " +
           "MAX(l.movieTitle), MAX(l.posterPath), COUNT(l)) " +
           "FROM MovieLog l WHERE l.createdAt >= :since AND l.posterPath IS NOT NULL " +
           "GROUP BY l.tmdbId, COALESCE(l.mediaType, 'movie') ORDER BY COUNT(l) DESC")
    List<CommunityPick> findCommunityPicks(@Param("since") LocalDateTime since, Pageable pageable);

    // Visioni di altri scelte nel Match con questa persona (watchedWith contiene il suo username)
    List<MovieLog> findByWatchedWithContaining(String username);
}
