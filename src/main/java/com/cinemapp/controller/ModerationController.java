package com.cinemapp.controller;

import com.cinemapp.dto.user.ReportDecisionRequest;
import com.cinemapp.dto.user.ReportItemDto;
import com.cinemapp.security.AuthFilter;
import com.cinemapp.service.ReportReviewService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;
import java.util.UUID;

// Pannello dei moderatori: segnalazioni aperte e decisioni
@RestController
@RequiredArgsConstructor
public class ModerationController {

    private final ReportReviewService reportReviewService;

    // Per l'app: mostrare o no la voce "Segnalazioni" nelle impostazioni, con il numero da controllare
    @GetMapping("/api/moderation/status")
    public ResponseEntity<Map<String, Object>> status(@RequestAttribute(AuthFilter.USER_ID) UUID me) {
        if (!reportReviewService.isModerator(me)) {
            return ResponseEntity.ok(Map.of("moderator", false, "open", 0));
        }
        return ResponseEntity.ok(Map.of("moderator", true, "open", reportReviewService.openCount(me)));
    }

    @GetMapping("/api/moderation/reports")
    public ResponseEntity<List<ReportItemDto>> open(@RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(reportReviewService.open(me));
    }

    @PostMapping("/api/moderation/reports/{report_id}")
    public ResponseEntity<Void> decide(@PathVariable("report_id") UUID reportId,
                                       @RequestBody ReportDecisionRequest request,
                                       @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        reportReviewService.decide(me, reportId, request.action());
        return ResponseEntity.noContent().build();
    }
}
