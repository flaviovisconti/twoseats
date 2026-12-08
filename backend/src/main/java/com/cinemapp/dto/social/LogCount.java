package com.cinemapp.dto.social;

import java.util.UUID;

// Risultato delle query di conteggio raggruppate per post (like, commenti)
public record LogCount(UUID logId, Long count) {
}
