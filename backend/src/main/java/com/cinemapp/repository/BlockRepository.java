package com.cinemapp.repository;

import com.cinemapp.entity.Block;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface BlockRepository extends JpaRepository<Block, UUID> {

    Optional<Block> findByBlockerIdAndBlockedId(UUID blockerId, UUID blockedId);

    boolean existsByBlockerIdAndBlockedId(UUID blockerId, UUID blockedId);

    // Persone bloccate da me, dalla più recente
    @Query("SELECT b FROM Block b JOIN FETCH b.blocked WHERE b.blocker.id = :userId ORDER BY b.createdAt DESC")
    List<Block> findByBlocker(@Param("userId") UUID userId);

    // Chi ho bloccato e chi ha bloccato me: i loro contenuti non si vedono
    @Query("SELECT CASE WHEN b.blocker.id = :userId THEN b.blocked.id ELSE b.blocker.id END " +
           "FROM Block b WHERE b.blocker.id = :userId OR b.blocked.id = :userId")
    List<UUID> findHiddenIds(@Param("userId") UUID userId);
}
