package com.cinemapp.service;

import com.cinemapp.dto.user.ReportRequest;
import com.cinemapp.dto.user.UserSummaryDto;
import com.cinemapp.entity.Block;
import com.cinemapp.entity.Report;
import com.cinemapp.entity.User;
import com.cinemapp.repository.BlockRepository;
import com.cinemapp.repository.FollowRepository;
import com.cinemapp.repository.ReportRepository;
import com.cinemapp.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

// Blocchi e segnalazioni
@Slf4j
@Service
@RequiredArgsConstructor
public class ModerationService {

    private static final int MAX_NOTE = 500;

    private final BlockRepository blockRepository;
    private final ReportRepository reportRepository;
    private final FollowRepository followRepository;
    private final UserRepository userRepository;

    // Bloccare toglie anche i "segui" in entrambe le direzioni
    @Transactional
    public void block(UUID me, UUID other) {
        if (me.equals(other)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Non puoi bloccare te stesso");
        }
        if (blockRepository.existsByBlockerIdAndBlockedId(me, other)) return;
        blockRepository.save(Block.builder().blocker(findUser(me)).blocked(findUser(other)).build());
        followRepository.findByFollowerIdAndFollowedId(me, other).ifPresent(followRepository::delete);
        followRepository.findByFollowerIdAndFollowedId(other, me).ifPresent(followRepository::delete);
    }

    @Transactional
    public void unblock(UUID me, UUID other) {
        blockRepository.findByBlockerIdAndBlockedId(me, other).ifPresent(blockRepository::delete);
    }

    @Transactional(readOnly = true)
    public List<UserSummaryDto> blocked(UUID me) {
        return blockRepository.findByBlocker(me).stream()
                .map(b -> new UserSummaryDto(b.getBlocked().getId(), b.getBlocked().getUsername(), false,
                        b.getBlocked().getAvatarVersion()))
                .toList();
    }

    @Transactional(readOnly = true)
    public boolean hasBlocked(UUID blocker, UUID blocked) {
        return blocker != null && blockRepository.existsByBlockerIdAndBlockedId(blocker, blocked);
    }

    // Le persone i cui contenuti l'utente non deve vedere (bloccate da lui o che l'hanno bloccato)
    @Transactional(readOnly = true)
    public Set<UUID> hiddenFor(UUID userId) {
        return userId == null ? Set.of() : new HashSet<>(blockRepository.findHiddenIds(userId));
    }

    public void requireNotBlocked(UUID me, UUID other) {
        if (me != null && hiddenFor(me).contains(other)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Non puoi interagire con questo utente");
        }
    }

    // Una persona segnala lo stesso contenuto una volta sola
    @Transactional
    public void report(UUID me, ReportRequest request) {
        Report.TargetType type = parse(Report.TargetType.class, request.type(), "Tipo di segnalazione non valido");
        Report.Reason reason = parse(Report.Reason.class, request.reason(), "Motivo non valido");
        if (request.targetId() == null || request.targetId().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Manca il contenuto da segnalare");
        }
        if (reportRepository.existsByReporterIdAndTargetTypeAndTargetId(me, type, request.targetId())) return;

        String note = request.note() == null ? null : request.note().trim();
        if (note != null && note.length() > MAX_NOTE) note = note.substring(0, MAX_NOTE);
        reportRepository.save(Report.builder()
                .reporter(findUser(me))
                .targetType(type)
                .targetId(request.targetId())
                .reason(reason)
                .note(note == null || note.isEmpty() ? null : note)
                .build());
        // Le segnalazioni si gestiscono dal pannello dei moderatori (ReportReviewService)
        log.warn("Nuova segnalazione: {} {} per {}", type, request.targetId(), reason);
    }

    private static <E extends Enum<E>> E parse(Class<E> type, String value, String error) {
        try {
            return Enum.valueOf(type, value == null ? "" : value.toUpperCase());
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, error);
        }
    }

    private User findUser(UUID id) {
        return userRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
    }
}
