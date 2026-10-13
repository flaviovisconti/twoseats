package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;
import java.util.UUID;

@Entity
@Table(name = "users")
@Data @NoArgsConstructor @AllArgsConstructor @Builder
public class User {
    
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    
    @Column(nullable = false, unique = true)
    private String username;
    
    @Column(nullable = false, unique = true)
    private String email;
    
    @Column(nullable = false)
    private String password;

    // Preferenze scelte nell'onboarding o dal profilo (null = mai impostate)
    @Column(name = "favorite_genres")
    private String favoriteGenres;   // id generi TMDB dei film, es. "28,35"

    @Column(name = "liked_seeds", columnDefinition = "TEXT")
    private String likedSeeds;       // titoli piaciuti indicati all'inizio, es. "movie:27205,tv:1396"

    @Column(name = "disliked_seeds", columnDefinition = "TEXT")
    private String dislikedSeeds;    // titoli da non consigliare

    // Sale quando l'utente cambia password o esce da tutti i dispositivi: i token vecchi non valgono più
    @Column(name = "token_version")
    private Integer tokenVersion;

    // false finché l'utente non apre il link dell'email di conferma.
    // null negli account creati prima della verifica: valgono come confermati
    @Column(name = "email_verified")
    private Boolean emailVerified;

    // Momento dell'ultima foto profilo caricata (millisecondi): entra nell'indirizzo dell'immagine,
    // così una foto nuova non viene confusa con quella in cache. null = nessuna foto, si mostra l'iniziale
    @Column(name = "avatar_version")
    private Long avatarVersion;

    @Column(name = "subscriptions")
    private String subscriptions;    // id TMDB delle piattaforme a cui è abbonato, es. "8,119"
}