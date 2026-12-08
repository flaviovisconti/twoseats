package com.cinemapp.service;

import com.cinemapp.dto.user.ReportItemDto;
import com.cinemapp.entity.Comment;
import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.Report;
import com.cinemapp.entity.User;
import com.cinemapp.repository.CommentRepository;
import com.cinemapp.repository.MovieLogRepository;
import com.cinemapp.repository.ReportRepository;
import com.cinemapp.repository.ReviewRepository;
import com.cinemapp.repository.UserRepository;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

// Pannello delle segnalazioni: le vedono e le gestiscono solo i moderatori,
// cioè gli username elencati in cinemapp.moderators (es. "flavio,anna")
@Slf4j
@Service
public class ReportReviewService {

    public static final String OPEN = "OPEN";
    public static final String DISMISSED = "DISMISSED";
    public static final String REMOVED = "REMOVED";

    private final ReportRepository reportRepository;
    private final MovieLogRepository logRepository;
    private final ReviewRepository reviewRepository;
    private final CommentRepository commentRepository;
    private final UserRepository userRepository;
    private final AvatarService avatarService;
    private final Set<String> moderators;

    public ReportReviewService(ReportRepository reportRepository,
                               MovieLogRepository logRepository,
                               ReviewRepository reviewRepository,
                               CommentRepository commentRepository,
                               UserRepository userRepository,
                               AvatarService avatarService,
                               @Value("${cinemapp.moderators:}") String moderators) {
        this.reportRepository = reportRepository;
        this.logRepository = logRepository;
        this.reviewRepository = reviewRepository;
        this.commentRepository = commentRepository;
        this.userRepository = userRepository;
        this.avatarService = avatarService;
        this.moderators = Arrays.stream(moderators.split(","))
                .map(s -> s.trim().toLowerCase())
                .filter(s -> !s.isEmpty())
                .collect(Collectors.toSet());
    }

    @Transactional(readOnly = true)
    public boolean isModerator(UUID userId) {
        return userRepository.findById(userId)
                .map(u -> moderators.contains(u.getUsername().toLowerCase()))
                .orElse(false);
    }

    @Transactional(readOnly = true)
    public long openCount(UUID me) {
        requireModerator(me);
        return reportRepository.countByStatus(OPEN);
    }

    // Una riga per contenuto segnalato (la prima segnalazione), dalla più vecchia
    @Transactional(readOnly = true)
    public List<ReportItemDto> open(UUID me) {
        requireModerator(me);
        Map<String, List<Report>> byTarget = new LinkedHashMap<>();
        for (Report r : reportRepository.findByStatusOrderByCreatedAtAsc(OPEN)) {
            byTarget.computeIfAbsent(r.getTargetType() + ":" + r.getTargetId(), k -> new java.util.ArrayList<>()).add(r);
        }
        return byTarget.values().stream().map(group -> toDto(group.get(0), group.size())).toList();
    }

    // Chiude tutte le segnalazioni aperte sullo stesso contenuto. REMOVE cancella la recensione
    // (il film resta nel diario dell'autore), il commento, o per un utente la foto profilo
    @Transactional
    public void decide(UUID me, UUID reportId, String action) {
        requireModerator(me);
        Report report = reportRepository.findById(reportId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Segnalazione non trovata"));
        String decision = action == null ? "" : action.trim().toUpperCase();
        String status = switch (decision) {
            case "DISMISS" -> DISMISSED;
            case "REMOVE" -> {
                removeContent(report);
                yield REMOVED;
            }
            default -> throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Azione non valida");
        };
        List<Report> same = reportRepository.findByTargetTypeAndTargetIdAndStatus(
                report.getTargetType(), report.getTargetId(), OPEN);
        same.forEach(r -> r.setStatus(status));
        reportRepository.saveAll(same);
        log.info("Segnalazione {} {}: {}", report.getTargetType(), report.getTargetId(), status);
    }

    private void removeContent(Report report) {
        switch (report.getTargetType()) {
            case LOG -> findLog(report).flatMap(reviewRepository::findByLog).ifPresent(reviewRepository::delete);
            case COMMENT -> parseId(report.getTargetId()).flatMap(commentRepository::findById)
                    .ifPresent(commentRepository::delete);
            // Per un utente si può togliere la foto profilo; i singoli contenuti si tolgono dalle loro segnalazioni
            case USER -> parseId(report.getTargetId()).ifPresent(avatarService::remove);
        }
    }

    private ReportItemDto toDto(Report r, long count) {
        User author = null;
        String title = null;
        String content = null;
        switch (r.getTargetType()) {
            case LOG -> {
                Optional<MovieLog> movieLog = findLog(r);
                if (movieLog.isPresent()) {
                    author = movieLog.get().getUser();
                    title = movieLog.get().getMovieTitle();
                    content = reviewRepository.findByLog(movieLog.get()).map(rv -> rv.getText()).orElse(null);
                }
            }
            case COMMENT -> {
                Optional<Comment> comment = parseId(r.getTargetId()).flatMap(commentRepository::findById);
                if (comment.isPresent()) {
                    author = comment.get().getUser();
                    title = comment.get().getLog().getMovieTitle();
                    content = comment.get().getText();
                }
            }
            case USER -> {
                author = parseId(r.getTargetId()).flatMap(userRepository::findById).orElse(null);
                content = author == null ? null : author.getUsername();
            }
        }
        return new ReportItemDto(r.getId(), r.getTargetType().name(), r.getTargetId(), r.getReason().name(),
                r.getNote(), r.getReporter() == null ? null : r.getReporter().getUsername(), r.getCreatedAt(), count,
                author == null ? null : author.getId(), author == null ? null : author.getUsername(),
                author == null ? null : author.getAvatarVersion(), title, content);
    }

    private Optional<MovieLog> findLog(Report r) {
        return parseId(r.getTargetId()).flatMap(logRepository::findById);
    }

    private static Optional<UUID> parseId(String id) {
        try {
            return Optional.of(UUID.fromString(id));
        } catch (IllegalArgumentException e) {
            return Optional.empty();
        }
    }

    private void requireModerator(UUID me) {
        if (!isModerator(me)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Solo i moderatori possono vedere le segnalazioni");
        }
    }
}
