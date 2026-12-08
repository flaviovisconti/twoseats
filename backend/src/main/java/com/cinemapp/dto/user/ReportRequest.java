package com.cinemapp.dto.user;

// type: LOG (recensione), COMMENT, USER. reason: SPOILER, OFFENSIVE, SPAM, OTHER
public record ReportRequest(String type, String targetId, String reason, String note) {
}
