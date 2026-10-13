package com.cinemapp.dto.user;

// DISMISS = la segnalazione non è fondata; REMOVE = togli la recensione o il commento segnalato
public record ReportDecisionRequest(String action) {
}
