package com.cinemapp.dto.user;

import java.time.LocalDateTime;
import java.util.UUID;

// Una segnalazione aperta, con il contenuto segnalato per poterla valutare senza cercarlo.
// reports = quante segnalazioni aperte ha lo stesso contenuto; content null se è già stato cancellato
public record ReportItemDto(
        UUID id,
        String type,
        String targetId,
        String reason,
        String note,
        String reporter,
        LocalDateTime createdAt,
        long reports,
        UUID authorId,
        String author,
        Long authorAvatarVersion,
        String title,
        String content) {
}
