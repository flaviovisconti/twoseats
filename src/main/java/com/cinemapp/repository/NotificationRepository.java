package com.cinemapp.repository;

import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.Notification;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.UUID;

public interface NotificationRepository extends JpaRepository<Notification, UUID> {

    @Query("SELECT n FROM Notification n LEFT JOIN FETCH n.actor LEFT JOIN FETCH n.log " +
           "WHERE n.recipient.id = :recipientId ORDER BY n.createdAt DESC")
    List<Notification> findLatest(@Param("recipientId") UUID recipientId, Pageable pageable);

    long countByRecipientIdAndReadFalse(UUID recipientId);

    @Modifying
    @Query("UPDATE Notification n SET n.read = true WHERE n.recipient.id = :recipientId AND n.read = false")
    int markAllRead(@Param("recipientId") UUID recipientId);

    // Togliere il Mi piace cancella anche la sua notifica
    @Modifying
    @Query("DELETE FROM Notification n WHERE n.actor.id = :actorId AND n.log = :log AND n.type = :type")
    void deleteFor(@Param("actorId") UUID actorId, @Param("log") MovieLog log,
                   @Param("type") Notification.Type type);

    @Modifying
    @Query("DELETE FROM Notification n WHERE n.actor.id = :actorId AND n.recipient.id = :recipientId " +
           "AND n.type = com.cinemapp.entity.Notification.Type.FOLLOW")
    void deleteFollow(@Param("actorId") UUID actorId, @Param("recipientId") UUID recipientId);

    // Cancellare un post cancella anche gli avvisi che lo riguardano
    @Modifying
    @Query("DELETE FROM Notification n WHERE n.log = :log")
    void deleteByLog(@Param("log") MovieLog log);
}
