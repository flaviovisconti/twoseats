package com.cinemapp.repository;

import com.cinemapp.entity.EmailToken;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

public interface EmailTokenRepository extends JpaRepository<EmailToken, UUID> {

    @Query("SELECT t FROM EmailToken t JOIN FETCH t.user WHERE t.tokenHash = :hash")
    Optional<EmailToken> findByTokenHash(@Param("hash") String hash);

    // Quante email dello stesso tipo sono partite di recente, per non mandarne a raffica
    long countByUserIdAndPurposeAndCreatedAtAfter(UUID userId, EmailToken.Purpose purpose, LocalDateTime after);

    // Quando un link viene usato, gli altri dello stesso tipo ancora validi non servono più
    @Modifying
    @Query("UPDATE EmailToken t SET t.usedAt = :now WHERE t.user.id = :userId AND t.purpose = :purpose AND t.usedAt IS NULL")
    void useAll(@Param("userId") UUID userId, @Param("purpose") EmailToken.Purpose purpose, @Param("now") LocalDateTime now);
}
