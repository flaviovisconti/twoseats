package com.cinemapp.controller;

import com.cinemapp.security.AuthFilter;
import com.cinemapp.service.AvatarService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;

// Foto profilo: caricamento e rimozione per sé (con il token), lettura pubblica per le immagini.
// L'indirizzo /avatars/{id}?v=... cambia a ogni foto nuova, quindi si può tenere in cache a lungo
@RestController
@RequiredArgsConstructor
public class AvatarController {

    private final AvatarService avatarService;

    @PostMapping(value = "/api/users/me/avatar", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<Map<String, Long>> upload(@RequestParam("file") MultipartFile file,
                                                    @RequestAttribute(AuthFilter.USER_ID) UUID me) throws IOException {
        return ResponseEntity.ok(Map.of("avatarVersion", avatarService.upload(me, file.getBytes())));
    }

    @DeleteMapping("/api/users/me/avatar")
    public ResponseEntity<Void> remove(@RequestAttribute(AuthFilter.USER_ID) UUID me) {
        avatarService.remove(me);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/avatars/{user_id}")
    public ResponseEntity<byte[]> image(@PathVariable("user_id") UUID userId) {
        return avatarService.image(userId)
                .map(bytes -> ResponseEntity.ok()
                        .contentType(MediaType.IMAGE_JPEG)
                        .cacheControl(CacheControl.maxAge(Duration.ofDays(365)).cachePublic())
                        .body(bytes))
                .orElse(ResponseEntity.notFound().build());
    }
}
