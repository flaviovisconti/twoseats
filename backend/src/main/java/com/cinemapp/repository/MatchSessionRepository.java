package com.cinemapp.repository;

import com.cinemapp.entity.MatchSession;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;
import java.util.UUID;

public interface MatchSessionRepository extends JpaRepository<MatchSession, UUID> {
    Optional<MatchSession> findByRoomCode(String roomCode);

    // Blocca la riga della stanza fino alla fine della transazione: se i due utenti
    // finiscono nello stesso istante, il secondo aspetta e vede il flag del primo
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT s FROM MatchSession s WHERE s.roomCode = :roomCode")
    Optional<MatchSession> findByRoomCodeForUpdate(@Param("roomCode") String roomCode);

    // Per i messaggi in tempo reale: l'utente è entrato in questa stanza?
    @Query("SELECT COUNT(m) > 0 FROM MatchMember m WHERE m.session.roomCode = :roomCode AND m.user.id = :userId")
    boolean isMember(@Param("roomCode") String roomCode, @Param("userId") UUID userId);
}
