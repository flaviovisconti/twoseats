package com.cinemapp.controller;

import com.cinemapp.dto.notification.NotificationDto;
import com.cinemapp.dto.user.PreferencesDto;
import com.cinemapp.dto.user.UserSummaryDto;
import com.cinemapp.security.AuthFilter;
import com.cinemapp.service.FollowService;
import com.cinemapp.service.NotificationService;
import com.cinemapp.service.PreferencesService;
import com.cinemapp.service.ModerationService;
import com.cinemapp.service.AccountService;
import com.cinemapp.service.UserService;
import com.cinemapp.dto.auth.AuthResponse;
import com.cinemapp.dto.user.ChangePasswordRequest;
import com.cinemapp.dto.user.ReportRequest;
import com.cinemapp.dto.user.DeleteAccountRequest;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;
import java.util.UUID;

// Persone: ricerca, seguire/smettere di seguire, notifiche
@RestController
@RequiredArgsConstructor
public class UserSocialController {

    private final FollowService followService;
    private final NotificationService notificationService;
    private final PreferencesService preferencesService;
    private final ModerationService moderationService;
    private final AccountService accountService;
    private final UserService userService;

    @GetMapping("/api/users/me/preferences")
    public ResponseEntity<PreferencesDto> getPreferences(@RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(preferencesService.get(me));
    }

    @PutMapping("/api/users/me/preferences")
    public ResponseEntity<PreferencesDto> savePreferences(@RequestBody PreferencesDto prefs,
                                                          @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(preferencesService.save(me, prefs));
    }

    @GetMapping("/api/users/search")
    public ResponseEntity<List<UserSummaryDto>> search(@RequestParam String query,
                                                       @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(followService.search(query, me));
    }

    @PostMapping("/api/users/{user_id}/follow")
    public ResponseEntity<Void> follow(@PathVariable("user_id") UUID userId,
                                       @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        followService.follow(me, userId);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/api/users/{user_id}/follow")
    public ResponseEntity<Void> unfollow(@PathVariable("user_id") UUID userId,
                                         @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        followService.unfollow(me, userId);
        return ResponseEntity.noContent().build();
    }

    // ---------- Blocchi e segnalazioni ----------

    @PostMapping("/api/users/{user_id}/block")
    public ResponseEntity<Void> block(@PathVariable("user_id") UUID userId,
                                      @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        moderationService.block(me, userId);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/api/users/{user_id}/block")
    public ResponseEntity<Void> unblock(@PathVariable("user_id") UUID userId,
                                        @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        moderationService.unblock(me, userId);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/api/users/me/blocks")
    public ResponseEntity<List<UserSummaryDto>> blocks(@RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(moderationService.blocked(me));
    }

    @PostMapping("/api/reports")
    public ResponseEntity<Void> report(@RequestBody ReportRequest request,
                                       @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        moderationService.report(me, request);
        return ResponseEntity.noContent().build();
    }

    // ---------- Account ----------

    // Tutti i propri dati, da scaricare come file
    @GetMapping("/api/users/me/export")
    public ResponseEntity<Map<String, Object>> export(@RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(accountService.export(me));
    }

    // Cambio password: gli altri dispositivi escono, questo riceve un token nuovo
    @PostMapping("/api/users/me/password")
    public ResponseEntity<AuthResponse> changePassword(@RequestBody ChangePasswordRequest request,
                                                       @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(userService.changePassword(me, request.currentPassword(), request.newPassword()));
    }

    // "Esci da tutti i dispositivi", compreso questo
    @PostMapping("/api/users/me/logout-all")
    public ResponseEntity<Void> logoutEverywhere(@RequestAttribute(AuthFilter.USER_ID) UUID me) {
        userService.logoutEverywhere(me);
        return ResponseEntity.noContent().build();
    }

    // Cancellazione definitiva, con la password come conferma
    @PostMapping("/api/users/me/delete")
    public ResponseEntity<Void> deleteAccount(@RequestBody DeleteAccountRequest request,
                                              @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        accountService.delete(me, request.password());
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/api/notifications")
    public ResponseEntity<List<NotificationDto>> notifications(@RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(notificationService.latest(me));
    }

    @GetMapping("/api/notifications/unread-count")
    public ResponseEntity<Map<String, Long>> unreadCount(@RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(Map.of("count", notificationService.unreadCount(me)));
    }

    @PostMapping("/api/notifications/read-all")
    public ResponseEntity<Void> markAllRead(@RequestAttribute(AuthFilter.USER_ID) UUID me) {
        notificationService.markAllRead(me);
        return ResponseEntity.noContent().build();
    }
}
