package com.cinemapp.service;

import com.cinemapp.dto.notification.NotificationDto;
import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.Notification;
import com.cinemapp.entity.User;
import com.cinemapp.repository.NotificationRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class NotificationService {

    private static final int PAGE_SIZE = 50;

    private final NotificationRepository notificationRepository;
    private final SimpMessagingTemplate messagingTemplate;
    private final com.cinemapp.repository.BlockRepository blockRepository;

    // Crea l'avviso (mai per le proprie azioni) e manda in tempo reale il nuovo numero di non lette
    @Transactional
    public void notify(User recipient, User actor, Notification.Type type, MovieLog log) {
        if (recipient.getId().equals(actor.getId())) return;
        // Niente avvisi tra persone che si sono bloccate
        if (blockRepository.existsByBlockerIdAndBlockedId(recipient.getId(), actor.getId())
                || blockRepository.existsByBlockerIdAndBlockedId(actor.getId(), recipient.getId())) return;

        notificationRepository.save(Notification.builder()
                .recipient(recipient)
                .actor(actor)
                .type(type)
                .log(log)
                .build());
        pushUnreadCountAfterCommit(recipient.getId());
    }

    // Avviso senza controllo sul destinatario: avvisi di Cinemapp (actor null) e scelte del Match,
    // che arrivano anche a chi ha scelto
    @Transactional
    public void notifySystem(User recipient, User actor, Notification.Type type, MovieLog log,
                             String tmdbId, String mediaType, String title, String detail) {
        notificationRepository.save(Notification.builder()
                .recipient(recipient)
                .actor(actor)
                .type(type)
                .log(log)
                .tmdbId(tmdbId)
                .mediaType(mediaType)
                .title(title)
                .detail(detail)
                .build());
        pushUnreadCountAfterCommit(recipient.getId());
    }

    @Transactional
    public void removeLike(UUID actorId, MovieLog log) {
        notificationRepository.deleteFor(actorId, log, Notification.Type.LIKE);
        pushUnreadCountAfterCommit(log.getUser().getId());
    }

    @Transactional
    public void deleteForLog(MovieLog log) {
        notificationRepository.deleteByLog(log);
    }

    @Transactional
    public void removeFollow(UUID actorId, UUID recipientId) {
        notificationRepository.deleteFollow(actorId, recipientId);
        pushUnreadCountAfterCommit(recipientId);
    }

    @Transactional(readOnly = true)
    public List<NotificationDto> latest(UUID recipientId) {
        return notificationRepository.findLatest(recipientId, PageRequest.of(0, PAGE_SIZE)).stream()
                .map(n -> {
                    MovieLog log = n.getLog();
                    User actor = n.getActor();
                    return new NotificationDto(
                            n.getId(),
                            n.getType().name(),
                            actor != null ? actor.getId() : null,
                            actor != null ? actor.getUsername() : null,
                            log != null ? log.getTmdbId() : n.getTmdbId(),
                            log != null ? log.mediaTypeOrDefault() : n.getMediaType(),
                            log != null ? log.getMovieTitle() : n.getTitle(),
                            log != null ? log.getId() : null,
                            n.getDetail(),
                            log != null ? log.getRating() : null,
                            Boolean.TRUE.equals(n.getRead()),
                            n.getCreatedAt());
                })
                .toList();
    }

    @Transactional(readOnly = true)
    public long unreadCount(UUID recipientId) {
        return notificationRepository.countByRecipientIdAndReadFalse(recipientId);
    }

    @Transactional
    public void markAllRead(UUID recipientId) {
        notificationRepository.markAllRead(recipientId);
        pushUnreadCountAfterCommit(recipientId);
    }

    // Il conteggio va mandato solo dopo il salvataggio, altrimenti l'app leggerebbe il valore vecchio
    private void pushUnreadCountAfterCommit(UUID recipientId) {
        Runnable push = () -> messagingTemplate.convertAndSend(
                "/topic/notifications/" + recipientId,
                notificationRepository.countByRecipientIdAndReadFalse(recipientId));

        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    push.run();
                }
            });
        } else {
            push.run();
        }
    }
}
