package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDateTime;
import java.util.UUID;

// Foto profilo, già ridotta e ricodificata dal server (JPEG quadrato, senza dati EXIF).
// Tabella a parte: le query sugli utenti non caricano l'immagine
@Entity
@Table(name = "user_avatars")
@Data @NoArgsConstructor @AllArgsConstructor @Builder
public class UserAvatar {

    @Id
    @Column(name = "user_id")
    private UUID userId;

    @Column(nullable = false)
    private byte[] image;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;
}
