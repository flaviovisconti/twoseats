package com.cinemapp.dto.auth;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.UUID;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class AuthResponse {
    private UUID id;
    private String username;
    private String email;
    private String token; // da mandare come "Authorization: Bearer <token>" in ogni chiamata;
                          // null dopo la registrazione, finché l'email non è confermata
    private Boolean emailVerified;
}