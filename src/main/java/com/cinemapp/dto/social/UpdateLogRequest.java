package com.cinemapp.dto.social;

// Modifica di una visione del proprio diario (es. il voto dopo una scelta del Match)
public record UpdateLogRequest(Double rating, String text, Boolean hasSpoilers, Boolean isRewatch) {
}
